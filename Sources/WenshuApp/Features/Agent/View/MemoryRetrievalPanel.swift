//
//  MemoryRetrievalPanel.swift · Wenshu
//
//  Right-bottom panel for DynamicZone showing memory retrieval.
//
//  Displays the memories retrieved for the current turn, with source
//  file paths. Shown alongside the main chat view as a side panel.
//

import SwiftUI
import WenshuAgent

struct MemoryRetrievalPanel: View {
    @State var entries: [MemoryAdapter.MemoryEntry]

    init(entries: [MemoryAdapter.MemoryEntry] = []) {
        self._entries = State(initialValue: entries)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                SFIcon("brain", style: .paneTab, color: IconColor.tint, matchingText: .headline)
                Text(String(localized: "b5.memoryretrievalpanel.l24.h99228791"))
                    .font(.headline)
                Spacer()
                Text(String(localized: "b5.memoryretrievalpanel.l27.h94615601"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            // STYLES-004 (2026-09-07): use the canonical content
            // inset modifier (= 18 PT horizontal + 6 PT top = the
            // 2026-09-07 round 2 audit recipe for memory panel).
            // Previously this was .padding(.horizontal,
            // chromePaddingChipHorizontal = 10 PT) + .padding(.top,
            // chromePaddingSmall = 6 PT) = 10 PT horizontal = too
            // tight (= the symptom reported: 'zone 6 too small').
            // chromePaddingLeading (= 8 PT per product convention; = the value
            // of DesignTokens.spacingStandard; = = the semantic name is
            // '.small' = 8 PT) = = the token declares itself as
            // `static let spacingStandard: CGFloat = 8` in DesignTokens.swift,
            // = = and this is that value; = = matches the rest of the
            // chrome (= zone chrome top bar uses 18 PT).
            .contentInsetStyle(.custom(18), edges: .horizontal)
            .padding(.top, DesignTokens.spacingTight)

            if entries.isEmpty {
                VStack {
                    Spacer()
                    Text(String(localized: "memory.no_entries"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(entries) { entry in
                            MemoryEntryRow(entry: entry)
                        }
                    }
                    // STYLES-004 (2026-09-07): use canonical 18 PT
                    // horizontal inset (= was 10 PT = too tight).
                    .contentInsetStyle(.custom(18), edges: .horizontal)
                }
            }
        }
        // Removed the chrome tier background tint (= .controlBackgroundColor
        // = #1E = visible chrome tier = lighter than the surrounding
        // pane content = creates a visible strip in the memory
        // panel area = gone per the 'go up another layer and
        // remove the background' cleanup round).
        // MemoryRetrievalPanel now matches the surrounding tool
        // zone's content tier (= no chrome tier distinction per
        // the chrome cleanup).
    }
}