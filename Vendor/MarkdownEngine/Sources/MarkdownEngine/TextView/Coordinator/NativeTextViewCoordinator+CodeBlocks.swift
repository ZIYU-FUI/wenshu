//
//  NativeTextViewCoordinator+CodeBlocks.swift
//  MarkdownEngine
//
//  Created by Luca Chen on 16.03.26.
//
//  Tracks code-block selections in the document so the host can render the
//  small "copy code" button overlay on top of every fenced code block. Skips
//  blocks the caret is currently inside (`activeTokenIndices`) to avoid the
//  button overlapping the cursor while editing.
//

import AppKit

extension NativeTextViewCoordinator {
    func updateCodeBlockSelection(textView: NSTextView, parsed: ParsedDocument? = nil) {
        guard let textContainer = textView.textContainer else {
            publishCodeBlockSelections([])
            return
        }

        // ⇒ ⇒ ⇒ AND THE OVERLAY DESCRIBES ONE DOCUMENT: = = the code-block
        // pairs and the text their ranges address are one document, = = and
        // the parse holds both. = = ⇒ ⇒ A block's language is read out of
        // its own fence, = = so one block costs the length of that block, = =
        // and not the length of the document.
        //
        // ⇒ ⇒ ⇒ AND THE DOCUMENT IS THE ONE THE DELEGATE HANDED OVER: = =
        // the delegate parses the text it changed and hands that parse over,
        // = = so the overlay's answer and the editor's answer are one
        // document. = = ⇒ ⇒ A scroll tick reads it (= = it derives
        // nothing), = = and the tick's own document work is therefore zero.
        //
        // ⇒ ⇒ ⇒ AND THE EXIT IS THE ENGINE'S OWN: = = a call that carries a
        // parse always goes on, = = and a call without one goes on only when
        // the cache holds blocks. = = ⇒ ⇒ The engine's layout claim sits
        // behind this exit, = = so the exit decides whether that claim is
        // reached = = and a width change (which retires the settled band)
        // must not find the claim re-armed behind it.
        if let parsed {
            cachedCodeBlockOverlay = CodeBlockOverlayDocument(
                pairs: parsed.codeBlockTokensWithIndices,
                text: parsed.nsText)
        } else if cachedCodeBlockOverlay?.pairs.isEmpty ?? true {
            publishCodeBlockSelections([])
            return
        }
        guard let overlay = cachedCodeBlockOverlay else { return }

        let scrollOffset = textView.enclosingScrollView?.contentView.bounds.origin ?? .zero

        // Identical inputs → identical selections. The delegate path calls
        // this twice per keystroke (selection change + textDidChange) and on
        // every caret move; skip the substring/language/viewRect work when
        // nothing relevant changed. Calls without `parsed` (document switch,
        // scroll hooks) always recompute.
        //
        // The key must include the FULL active-token set, not just its code
        // intersection: a caret move INTO a standalone block (block-LaTeX /
        // table) toggles that block between its rendered image and raw source
        // — a real height change that shifts a code block below it to a new Y
        // — while leaving version, scroll, width, and the code∩active set
        // unchanged. Keying on the whole active set makes any such toggle
        // (the only same-version event that moves layout) recompute. Text
        // edits are covered by the bumped version; the twice-per-keystroke
        // redundancy still dedupes because both calls share one active set.
        if let parsed {
            let key = (parsed.version, scrollOffset.y, textContainer.containerSize.width,
                       activeTokenIndices)
            if let last = lastCodeSelKey, last == key { return }
            lastCodeSelKey = key
        } else {
            lastCodeSelKey = nil
        }

        // ⇒ ⇒ ⇒ AND THE ONE-SHOT LAYOUT STAYS WHERE THE ENGINE PUT IT: = =
        // the document's layout is settled once per document, = = and the
        // engine claims it here = = where the overlay's own pass reaches it.
        // = = ⇒ ⇒ A tick that re-claimed it would re-arm the settled band a
        // width change retired, = = and the tick that should have walked
        // from the head would walk nothing.
        ensureDocumentLayoutIfNeeded(textView: textView)

        // ⇒ ⇒ ⇒ NO LISTENER, NO OVERLAY: = = the selections are handed to
        // the host's overlay, = = and a host that has no overlay must not pay
        // for the geometry. = = ⇒ ⇒ The scroll tick calls this on every
        // frame, = = and the geometry is the tick's largest cost.
        guard onCodeBlockSelectionChange != nil else { return }

        // ⇒ ⇒ ⇒ THE TEXT IS THE OVERLAY'S OWN, NOT A COPY OF THE DOCUMENT:
        // = = the document was built from that text, = = and it kept it, = =
        // so the ranges below address the text the document was made from.
        // = = ⇒ ⇒ A tick reads that text, = = and does not copy the
        // document out of the view to do it.
        let nsText = overlay.text
        // The overlay's pairs can be one async hop older than the view (a
        // document swap queued its update): the view's own length says
        // whether they still fit, = = and that answer costs nothing.
        guard let liveLength = textView.textStorage?.length else { return }
        let fits = min(liveLength, nsText.length)

        // Only on-screen code blocks have a visible copy button. Computing a
        // viewRect (and copying the code) for every block in the document is
        // O(doc) and dominates large files; cull to the laid-out viewport range
        // — scroll hooks recompute as blocks come into view.
        let visibleRange: NSRange? = {
            guard let tlm = textView.textLayoutManager,
                  let vp = tlm.textViewportLayoutController.viewportRange else { return nil }
            let start = tlm.offset(from: tlm.documentRange.location, to: vp.location)
            return NSRange(location: start, length: tlm.offset(from: vp.location, to: vp.endLocation))
        }()

        let selections: [CodeBlockSelection] = overlay.pairs.compactMap { originalIndex, token in
            guard !activeTokenIndices.contains(originalIndex) else { return nil }
            // Cached tokens can be stale for one async hop after a document swap
            // (shorter new text, queued update still holding the old parse). Skip
            // out-of-bounds tokens; the next parse refreshs the cache.
            guard NSMaxRange(token.range) <= fits,
                  NSMaxRange(token.contentRange) <= fits else { return nil }
            if let visibleRange, NSIntersectionRange(token.range, visibleRange).length == 0 { return nil }
            guard var boundingRect = textView.viewRect(forCharacterRange: token.range, using: layoutBridge) else { return nil }

            boundingRect.origin.x = textView.frame.origin.x + textView.textContainerOrigin.x - scrollOffset.x
            boundingRect.size.width = textContainer.containerSize.width

            // ⇒ ⇒ ⇒ THE FENCE CARRIES THE LANGUAGE: = = the language is
            // the text between the fence and its line break, = = so the
            // fence's own text answers it. = = ⇒ ⇒ The lookup reads the
            // fence, = = and the block's own text is already read, = = so
            // one block costs its own length.
            let fence = token.markerRanges.first.map { nsText.substring(with: $0) } ?? ""
            return CodeBlockSelection(
                id: originalIndex,
                rect: boundingRect,
                language: MarkdownTokenizer.extractLanguage(from: token, fence: fence),
                code: nsText.substring(with: token.contentRange)
            )
        }

        publishCodeBlockSelections(selections)
    }

    /// Hand the overlay description to the embedder — once, and only when it
    /// differs from the last one handed over.
    ///
    /// The scroll tick re-derives this on every bounds change (the copy buttons
    /// have to follow the text), and a re-derivation with nothing in it, or with
    /// the same blocks in the same places, is not a change. Publishing it anyway
    /// costs the embedder a state write and the body pass that follows it —
    /// Wenshu wires no overlay today, so nothing listens, but the engine's own
    /// contract should not be "shout the same answer at every tick".
    func publishCodeBlockSelections(_ selections: [CodeBlockSelection]) {
        if let last = lastEmittedCodeBlockSelections, last == selections { return }
        lastEmittedCodeBlockSelections = selections
        onCodeBlockSelectionChange?(selections)
    }
}
