// ============================================================
// PatternManager.swift
// Pattern library — save, load, delete, and open for editing.
// ============================================================

import SwiftUI

// MARK: ── Pattern Manager (router) ───────────────────────

struct PatternManager: View {
    @ObservedObject var engine: SamplerEngine
    @Binding var saveName: String
    @State private var editingID: UUID? = nil

    var body: some View {
        if let id = editingID,
           let idx = engine.savedPatterns.firstIndex(where: { $0.id == id }) {
            PianoRollView(engine: engine,
                          patternIndex: idx,
                          onClose: { editingID = nil })
        } else {
            PatternLibraryView(engine: engine,
                               saveName: $saveName,
                               onEdit: { editingID = $0 })
        }
    }
}

// MARK: ── Pattern Library ─────────────────────────────────

struct PatternLibraryView: View {
    @ObservedObject var engine: SamplerEngine
    @Binding var saveName: String
    let onEdit: (UUID) -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            toolbar
            content
        }
        .background(Color.dtBG)
    }

    // MARK: Sub-views

    private var header: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Color.dtOrange).frame(width: 2, height: 14).cornerRadius(1)
            Text("PATTERNS")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundColor(.dtFull).kerning(3)
            Spacer()
            Text("\(engine.savedPatterns.count)/16")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.dtDim)
        }
        .padding(.horizontal, 12).frame(height: 34)
        .background(Color.dtPanel)
        .overlay(Rectangle().fill(Color.dtBorder).frame(height: 1), alignment: .bottom)
    }

    private var toolbar: some View {
        HStack(spacing: 6) {
            TextField("Name", text: $saveName)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.dtFull)
                .padding(.horizontal, 9).padding(.vertical, 6)
                .background(Color.dtBG).cornerRadius(3)
                .overlay(RoundedRectangle(cornerRadius: 3)
                    .stroke(Color.dtBorder, lineWidth: 0.75))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.characters)
                .frame(maxWidth: 150)

            Button { save() } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus").font(.system(size: 10, weight: .black))
                    Text("SAVE").font(.system(size: 10, weight: .black, design: .monospaced)).kerning(1)
                }
                .foregroundColor(.black).padding(.horizontal, 10).padding(.vertical, 6)
                .background(Color.dtOrange).cornerRadius(3)
            }

            Button { newEmpty() } label: {
                HStack(spacing: 4) {
                    Image(systemName: "doc.badge.plus").font(.system(size: 10, weight: .black))
                    Text("NEW").font(.system(size: 10, weight: .black, design: .monospaced)).kerning(1)
                }
                .foregroundColor(.dtCyan)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Color.dtCyan.opacity(0.12)).cornerRadius(3)
                .overlay(RoundedRectangle(cornerRadius: 3)
                    .stroke(Color.dtCyan.opacity(0.35), lineWidth: 0.75))
            }
            Spacer()
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Color.dtPanel)
        .overlay(Rectangle().fill(Color.dtBorder).frame(height: 1), alignment: .bottom)
    }

    @ViewBuilder
    private var content: some View {
        if engine.savedPatterns.isEmpty {
            VStack(spacing: 8) {
                Spacer()
                Image(systemName: "music.note.list")
                    .font(.system(size: 22)).foregroundColor(.dtDim)
                Text("NO PATTERNS YET")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.dtDim).kerning(2)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(engine.savedPatterns) { saved in
                        PatternRow(engine: engine,
                                   saved: saved,
                                   onEdit: { onEdit(saved.id) })
                    }
                }
            }
        }
    }

    // MARK: Actions

    private func save() {
        let n = saveName.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, engine.savedPatterns.count < 16 else { return }
        engine.saveCurrentPattern(name: n)
    }

    private func newEmpty() {
        let n = saveName.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, engine.savedPatterns.count < 16 else { return }
        engine.newEmptyPattern(name: n)
    }
}

// MARK: ── Pattern Row ─────────────────────────────────────

struct PatternRow: View {
    @ObservedObject var engine: SamplerEngine
    let saved:  SavedPattern
    let onEdit: () -> Void

    private var isActive: Bool {
        zip(engine.pattern, saved.steps).allSatisfy { $0.pads == $1.pads }
    }

    var body: some View {
        HStack(spacing: 6) {
            stepPreview
            Text(saved.name)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(isActive ? .dtOrange : .dtFull)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            actionButtons
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(isActive ? Color.dtOrange.opacity(0.06) : Color.clear)
        .overlay(Rectangle().fill(Color.dtBorder).frame(height: 0.5), alignment: .bottom)
    }

    private var stepPreview: some View {
        VStack(spacing: 2) {
            ForEach([0..<16, 16..<32, 32..<48, 48..<64], id: \.lowerBound) { range in
                HStack(spacing: 1) {
                    ForEach(range, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 1)
                            .fill(saved.steps[i].pads.isEmpty
                                  ? Color.dtSurf
                                  : Color.dtOrange.opacity(0.85))
                            .frame(width: 6, height: 5)
                    }
                }
            }
        }
        .padding(4).background(Color.dtBG).cornerRadius(3)
    }

    private var actionButtons: some View {
        HStack(spacing: 4) {
            iconButton(icon: "arrowshape.right.fill",
                       fg: isActive ? .dtOrange : .dtLabel,
                       bg: isActive ? Color.dtOrange.opacity(0.15) : Color.dtSurf,
                       border: isActive ? Color.dtOrange.opacity(0.4) : Color.dtBorder)
            { engine.loadPattern(saved) }

            iconButton(icon: "pencil", fg: .dtCyan,
                       bg: Color.dtCyan.opacity(0.1),
                       border: Color.dtCyan.opacity(0.3))
            { onEdit() }

            iconButton(icon: "trash", fg: .dtDim,
                       bg: Color.dtSurf, border: Color.dtBorder)
            { engine.deleteSavedPattern(id: saved.id) }
        }
    }

    private func iconButton(icon: String, fg: Color,
                             bg: Color, border: Color,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(fg)
                .frame(width: 28, height: 28)
                .background(bg).cornerRadius(3)
                .overlay(RoundedRectangle(cornerRadius: 3)
                    .stroke(border, lineWidth: 0.75))
        }
    }
}
