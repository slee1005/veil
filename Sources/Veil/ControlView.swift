import SwiftUI

private enum Palette {
    static let background = Color(red: 0.065, green: 0.078, blue: 0.09)
    static let surface = Color(red: 0.10, green: 0.12, blue: 0.135)
    static let accent = Color(red: 0.57, green: 0.94, blue: 0.79)
    static let secondary = Color(red: 0.60, green: 0.66, blue: 0.69)
}

struct ControlView: View {
    @ObservedObject var store: MaskStore
    let finishPlacement: () -> Void
    var snapshotMode = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(Color.white.opacity(0.04))
            if snapshotMode {
                GeometryReader { geometry in
                    workspaceContent.frame(width: geometry.size.width, alignment: .topLeading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(height: geometry.size.height, alignment: .top).clipped()
                }
            } else {
                ScrollView { workspaceContent }
            }
            Divider().overlay(Color.white.opacity(0.04))
            footer
        }
        .background(Palette.background)
        .foregroundStyle(.white)
        .tint(Palette.accent)
        .preferredColorScheme(.dark)
        .frame(minWidth: 410, minHeight: 620)
    }

    private var workspaceContent: some View {
        VStack(alignment: .leading, spacing: 20) {
            maskList
            if let mask = store.selected { editor(mask) }
            sharingNote
            if let message = store.shortcutMessage {
                Label(message, systemImage: "keyboard.badge.ellipsis")
                    .font(.caption).foregroundStyle(.orange)
            }
        }.padding(24)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(Palette.accent.opacity(0.12))
                    Image(systemName: "rectangle.inset.filled.and.person.filled")
                        .font(.system(size: 24, weight: .medium)).foregroundStyle(Palette.accent)
                }.frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text("VEIL").font(.system(size: 21, weight: .bold, design: .rounded)).tracking(4)
                    Text(tr("미팅을 위한 화면 가리개", "Your screen, selectively shared")).font(.system(size: 11)).foregroundStyle(Palette.secondary)
                }
                Spacer()
                HStack(spacing: 5) {
                    Circle().fill(store.isVisible && !store.masks.isEmpty ? Palette.accent : .orange)
                        .frame(width: 5, height: 5)
                    Text(store.masks.isEmpty ? tr("가림창 없음", "No masks") : store.isVisible ? tr("표시 중", "Visible") : tr("숨김 중", "Hidden"))
                        .font(.system(size: 11, weight: .medium))
                }
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(Color.white.opacity(0.05), in: Capsule())
            }
            Text(tr("보여줄 것만, 보여주세요.", "Share only what you choose."))
                .font(.system(size: 23, weight: .semibold)).tracking(-0.7)
        }
        .padding(.horizontal, 24).padding(.top, 38).padding(.bottom, 22)
    }

    private var maskList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionLabel(tr("가릴 영역", "YOUR MASKS"), detail: "\(store.masks.count)")
                Spacer()
                Button { store.add() } label: {
                    Label(tr("추가", "Add"), systemImage: "plus").font(.system(size: 12, weight: .semibold))
                }.buttonStyle(.plain).foregroundStyle(Palette.accent)
                    .keyboardShortcut("n", modifiers: .command)
                    .help(tr("새 가림창 · ⌃⌥⌘N", "New mask · ⌃⌥⌘N"))
                    .accessibilityIdentifier("addMask")
            }
            Text(tr("개수 제한 없이 추가할 수 있습니다.", "Add as many masks as you need."))
                .font(.system(size: 10)).foregroundStyle(Palette.secondary)
            if store.masks.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "rectangle.dashed").font(.system(size: 28)).foregroundStyle(Palette.accent)
                    Text(tr("가리고 싶은 곳에 창을 놓아보세요.", "Place a mask over anything you want to cover.")).font(.system(size: 12))
                    Button(tr("첫 가림창 만들기", "Create your first mask")) { store.add() }.buttonStyle(.bordered)
                }.frame(maxWidth: .infinity).padding(.vertical, 28)
                    .background(Palette.surface, in: RoundedRectangle(cornerRadius: 12))
            } else {
                if snapshotMode {
                    maskRows.frame(height: min(CGFloat(store.masks.count) * 58 - 6, 168), alignment: .top).clipped()
                } else {
                    ScrollView { maskRows }
                        .frame(height: min(CGFloat(store.masks.count) * 58 - 6, 168))
                }
            }
        }
    }

    private var maskRows: some View {
        VStack(spacing: 6) {
            ForEach(store.masks) { mask in maskRow(mask) }
        }
    }

    private func maskRow(_ mask: Mask) -> some View {
        HStack(spacing: 12) {
            Image(systemName: mask.mode.symbol)
                .font(.system(size: 17)).foregroundStyle(Palette.accent)
                .frame(width: 32, height: 32)
                .background(Palette.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 3) {
                Text(mask.name.isEmpty ? tr("가림창", "Mask") : mask.name)
                    .font(.system(size: 12, weight: .medium)).lineLimit(1)
                Text("\(mask.mode.title) · \(Int(mask.frame.width)) × \(Int(mask.frame.height))")
                    .font(.system(size: 10, design: .monospaced)).foregroundStyle(Palette.secondary)
            }
            Spacer(minLength: 2)
            Button {
                store.update(mask.id) { $0.isLocked.toggle() }
            } label: {
                Image(systemName: mask.isLocked ? "lock.fill" : "lock.open")
                    .font(.system(size: 12)).frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .foregroundStyle(mask.isLocked ? Palette.accent : Palette.secondary)
            .help(mask.isLocked ? tr("잠금 해제", "Unlock") : tr("위치 잠금 · 뒤의 앱 클릭 허용", "Lock position and allow clicks through"))
            .accessibilityLabel("\(mask.name) \(mask.isLocked ? tr("잠금 해제", "Unlock") : tr("잠금", "Lock"))")
            if snapshotMode {
                Image(systemName: "ellipsis").frame(width: 20, height: 28)
            } else {
                Menu {
                    Button(tr("복제", "Duplicate")) { store.duplicate(mask.id) }
                    Button(tr("삭제", "Delete"), role: .destructive) { store.remove(mask.id) }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 20, height: 28)
                }.menuStyle(.borderlessButton).fixedSize().frame(width: 20)
                    .accessibilityLabel("\(mask.name) \(tr("더 보기", "More options"))")
            }
        }
        .padding(.horizontal, 10).frame(height: 52)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10)
            .strokeBorder(store.selectedID == mask.id ? Palette.accent.opacity(0.65) : .clear, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { store.select(mask.id) }
    }

    private func editor(_ mask: Mask) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                sectionLabel(tr("선택한 가림창", "SELECTED MASK"))
                Spacer()
                if snapshotMode {
                    Text(mask.name).font(.system(size: 12)).lineLimit(1)
                        .frame(maxWidth: 160, alignment: .trailing)
                } else {
                    TextField(tr("이름", "Name"), text: binding(mask.id, \.name, fallback: mask.name))
                        .font(.system(size: 12)).multilineTextAlignment(.trailing)
                        .textFieldStyle(.plain).frame(maxWidth: 160)
                        .accessibilityLabel(tr("가림창 이름", "Mask name"))
                }
            }
            HStack(spacing: 8) {
                ForEach(MaskMode.allCases, id: \.self) { mode in
                    Button { store.update(mask.id) { $0.mode = mode } } label: {
                        Label(mode.title, systemImage: mode.symbol)
                            .font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .foregroundStyle(mask.mode == mode ? Palette.background : Palette.secondary)
                            .background(mask.mode == mode ? Palette.accent : Palette.surface,
                                        in: RoundedRectangle(cornerRadius: 8))
                    }.buttonStyle(.plain)
                        .accessibilityAddTraits(mask.mode == mode ? .isSelected : [])
                }
            }
            HStack(spacing: 8) {
                Text(tr("모양", "Shape")).font(.system(size: 12)).foregroundStyle(Palette.secondary)
                Spacer()
                ForEach(MaskShape.allCases, id: \.self) { shape in
                    Button { store.setShape(mask.id, to: shape) } label: {
                        Label(shape.title, systemImage: shape.symbol)
                            .font(.system(size: 11)).padding(.horizontal, 11).padding(.vertical, 7)
                            .foregroundStyle(mask.shape == shape ? Palette.accent : Palette.secondary)
                            .background(mask.shape == shape ? Palette.accent.opacity(0.12) : Palette.surface,
                                        in: RoundedRectangle(cornerRadius: 6))
                    }.buttonStyle(.plain)
                        .accessibilityAddTraits(mask.shape == shape ? .isSelected : [])
                }
            }
            if mask.mode == .blur {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(tr("블러 강도", "Blur strength")).font(.system(size: 12))
                        Spacer()
                        Text("\(Int(mask.blurStrength * 100))%")
                            .font(.system(size: 12, design: .monospaced)).foregroundStyle(Palette.accent)
                    }
                    if snapshotMode {
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Palette.secondary.opacity(0.3)).frame(height: 4)
                                Capsule().fill(Palette.accent).frame(width: max(4, geometry.size.width * mask.blurStrength), height: 4)
                                Circle().fill(.white).frame(width: 12, height: 12)
                                    .offset(x: (geometry.size.width - 12) * mask.blurStrength)
                            }.frame(height: 20)
                        }.frame(height: 20)
                    } else {
                        Slider(value: binding(mask.id, \.blurStrength, fallback: mask.blurStrength), in: 0...1)
                            .accessibilityLabel(tr("블러 강도", "Blur strength"))
                    }
                    HStack {
                        Text(tr("거의 선명", "Nearly clear"))
                        Spacer()
                        Button(tr("약하게 10%", "Light · 10%")) { store.update(mask.id) { $0.blurStrength = 0.1 } }
                            .buttonStyle(.plain).foregroundStyle(Palette.accent)
                        Spacer()
                        Text(tr("강하게", "Strong"))
                    }.font(.system(size: 10)).foregroundStyle(Palette.secondary)
                }
            } else {
                Label(tr("불투명한 단색으로 영역을 완전히 덮습니다.", "An opaque cover that fully hides the area."), systemImage: "shield.fill")
                    .font(.system(size: 11)).foregroundStyle(Palette.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
            }
            if snapshotMode {
                HStack {
                    lockLabel(mask)
                    Spacer()
                    Capsule().fill(mask.isLocked ? Palette.accent : Palette.secondary.opacity(0.35))
                        .frame(width: 32, height: 18)
                        .overlay(Circle().fill(.white).frame(width: 14, height: 14)
                            .offset(x: mask.isLocked ? 6 : -6))
                }
            } else {
                Toggle(isOn: binding(mask.id, \.isLocked, fallback: mask.isLocked)) {
                    lockLabel(mask)
                }.toggleStyle(.switch).controlSize(.small)
            }
        }
    }

    private func lockLabel(_ mask: Mask) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("위치와 크기 잠금", "Lock position & size")).font(.system(size: 12, weight: .medium))
            Text(mask.isLocked ? tr("뒤의 앱을 클릭할 수 있습니다.", "Clicks pass through to the app underneath.") : tr("창을 드래그하고 가장자리로 크기를 조절하세요.", "Drag to move. Drag an edge or corner to resize."))
                .font(.system(size: 10)).foregroundStyle(Palette.secondary)
        }
    }

    private var sharingNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "display").font(.system(size: 15)).foregroundStyle(Palette.accent)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 5) {
                Text(tr("미팅에서는 ‘전체 화면’을 공유하세요", "Share your entire screen in meetings"))
                    .font(.system(size: 11, weight: .semibold))
                Text(tr("공유 미리보기에서 가림창이 보이는지 확인하세요. 민감한 정보에는 ‘완전 가림’을 사용하세요.", "Check that masks appear in the sharing preview. Use Solid Cover for sensitive information."))
                    .font(.system(size: 10)).foregroundStyle(Palette.secondary)
                    .fixedSize(horizontal: false, vertical: true).lineSpacing(3)
            }
        }
        .padding(13).frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.accent.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
    }

    private var footer: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Button { store.toggleVisibility() } label: {
                    Label(store.isVisible ? tr("모두 숨기기", "Hide All") : tr("모두 표시", "Show All"), systemImage: store.isVisible ? "eye.slash" : "eye")
                        .frame(maxWidth: .infinity)
                }.help(tr("전체 표시 전환 · ⌃⌥⌘H", "Toggle all masks · ⌃⌥⌘H"))
                Button { store.setAllSolid() } label: {
                    Label(tr("모두 완전 가림", "Cover All"), systemImage: "shield.fill").frame(maxWidth: .infinity)
                }.help(tr("모든 가림창을 불투명하게 표시", "Make all masks fully opaque"))
            }
            .font(.system(size: 11, weight: .medium)).buttonStyle(.bordered).controlSize(.large)
            .disabled(store.masks.isEmpty)

            Button(action: finishPlacement) {
                HStack {
                    Image(systemName: "checkmark.shield")
                    Text(tr("배치 완료 · 잠그고 패널 숨기기", "Done · Lock & Hide Controls"))
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.background).frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(Palette.accent, in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain).disabled(store.masks.isEmpty)
            .opacity(store.masks.isEmpty ? 0.4 : 1)
            .accessibilityIdentifier("finishPlacement")
            HStack {
                Text(tr("패널 다시 열기", "Reopen controls"))
                Spacer()
                Text("⌃ ⌥ ⌘ P").font(.system(size: 11, design: .monospaced))
            }.font(.system(size: 10)).foregroundStyle(Palette.secondary)
        }
        .padding(.horizontal, 24).padding(.vertical, 18)
    }

    private func sectionLabel(_ title: String, detail: String? = nil) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Palette.secondary)
            if let detail {
                Text(detail).font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Palette.accent)
            }
        }
    }

    private func binding<Value>(_ id: UUID, _ keyPath: WritableKeyPath<Mask, Value>, fallback: Value) -> Binding<Value> {
        Binding(get: { store.masks.first(where: { $0.id == id })?[keyPath: keyPath] ?? fallback },
                set: { value in store.update(id) { $0[keyPath: keyPath] = value } })
    }
}
