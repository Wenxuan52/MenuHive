import SwiftUI

struct HoneyIcon: View {
    let app: TargetApp
    let badge: Badge
    let size: CGFloat
    let hovered: Bool
    var body: some View {
        let compact = size < 52
        Image(nsImage: app.icon)
            .resizable()
            .frame(width: size * 1.22, height: size * 1.22)
            .frame(width: size, height: size)
            .background(.white)
            .clipShape(Circle())
            .overlay(Circle().stroke(.white.opacity(0.34), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
            .overlay(alignment: .topTrailing) {
                if let text = badge.short {
                    Text(text).font(.system(size: compact ? 10 : 13, weight: .bold, design: .rounded))
                        .monospacedDigit().foregroundStyle(.white).padding(.horizontal, compact ? 4 : 5)
                        .frame(minWidth: compact ? 17 : 22, minHeight: compact ? 17 : 22)
                        .background(Color(red: 0.92, green: 0.10, blue: 0.18), in: Capsule())
                        .overlay(Capsule().stroke(.white, lineWidth: 1.6))
                        .offset(x: text.count > 2 ? 8 : 2, y: -1)
                } else if badge == .dot {
                    Circle().fill(.red).frame(width: 14, height: 14)
                        .overlay(Circle().stroke(.white, lineWidth: 1.8)).offset(x: -2, y: 2)
                }
            }
            .scaleEffect(hovered ? 1.075 : 1)
            .contentShape(Circle())
    }
}

struct HivePanel: View {
    private static let toolbarHeight: CGFloat = 44
    private static let bottomInset: CGFloat = 5
    static let size = NSSize(width: Honeycomb.viewport.width,
                             height: Honeycomb.viewport.height + toolbarHeight + bottomInset)
    @ObservedObject var model: HiveModel
    @State private var hover: Int?
    @State private var pan: CGPoint = .zero
    @State private var selectedSlot: Int?
    @State private var moving: SlotDrag?
    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reducedMotion

    private func chooseSlot(_ i: Int) {
        guard model.favorites.indices.contains(i) else { return }
        switch model.favoriteEdit {
        case .arrange:
            if let first = selectedSlot {
                selectedSlot = nil
                model.swapFavorites(first, i)
            } else {
                selectedSlot = i
            }
        case .replace: model.replaceFavorite(at: i)
        case nil: model.open(model.favorites[i])
        }
    }

    private func arrange(_ drag: SlotDrag, finished: Bool) {
        guard case .arrange = model.favoriteEdit else { return }
        selectedSlot = nil
        moving = finished ? nil : drag
        if finished, let target = drag.target { model.swapFavorites(drag.source, target) }
    }

    private func honeycomb(_ grid: Honeycomb) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(model.favorites.enumerated()), id: \.element.id) { i, app in
                let tile = grid.tile(i, at: pan)
                let badge = model.state.badges[app.id] ?? .unknown
                let lifted = moving?.source == i
                let marked = selectedSlot == i || moving?.target == i
                HoneyIcon(app: app, badge: badge, size: tile.diameter, hovered: hover == i || lifted)
                    .animation(reducedMotion ? nil : .easeOut(duration: 0.10), value: hover == i)
                    .overlay {
                        if marked && !lifted {
                            Circle().stroke(Color.accentColor, lineWidth: 2.5).padding(-3)
                        }
                    }
                    .offset(lifted ? (moving?.translation ?? .zero) : .zero)
                    .zIndex(lifted ? 1 : 0)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(app.name + "，" + badge.detail)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { chooseSlot(i) }
                    .position(tile.position)
            }
        }
        .frame(width: Honeycomb.viewport.width, height: Honeycomb.viewport.height, alignment: .topLeading)
        .clipped()
        .overlay {
            PanSurface(grid: grid, offset: $pan, hover: $hover,
                       onBlank: { selectedSlot = nil },
                       onArrange: model.favoriteEdit == nil ? nil : arrange,
                       open: chooseSlot)
                .accessibilityHidden(true)
        }
    }

    private var ordered: some View {
        let results = model.apps
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(results.enumerated()), id: \.element.id) { i, app in
                    let badge = model.state.badges[app.id] ?? .unknown
                    let starred = model.isStarred(app)
                    HStack(spacing: 6) {
                        Button { model.open(app) } label: {
                            HStack(spacing: 10) {
                                Image(nsImage: app.icon).resizable().frame(width: 35, height: 35)
                                Text(app.name).fontWeight(.medium).lineLimit(1)
                                Spacer()
                                if let text = badge.short {
                                    Text(text).font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white).padding(.horizontal, 6)
                                        .frame(minWidth: 20, minHeight: 20).background(.red, in: Capsule())
                                } else if badge == .dot {
                                    Circle().fill(.red).frame(width:10, height:10)
                                }
                            }
                            .frame(height:38)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(app.name + "，" + badge.detail)
                        .help("右键管理蜂窝")
                        Button { model.toggleListStar(app) } label: {
                            Image(systemName: starred ? "star.fill" : "star")
                                .font(.system(size:13, weight:.medium))
                                .foregroundStyle(starred ? Color.orange : Color.secondary.opacity(0.6))
                                .frame(width:26,height:32).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(starred ? "取消列表置顶" : "在列表置顶")
                        .accessibilityLabel((starred ? "取消列表置顶 " : "在列表置顶 ") + app.name)
                    }
                    .padding(.leading,9).padding(.trailing,6)
                    .contentShape(Rectangle())
                    .contextMenu {
                        if model.isInHive(app) {
                            Button("从蜂窝移除") { model.remove(app) }
                        } else {
                            if model.favorites.count < Honeycomb.favoriteLimit {
                                Button("加入蜂窝") { model.addFavorite(app) }
                            }
                            if !model.favorites.isEmpty {
                                Button("替换蜂窝中的应用…") { model.addFavorite(app, replacing: true) }
                            }
                        }
                    }
                    .background(hover == i ? Color.primary.opacity(0.07) : .clear, in: RoundedRectangle(cornerRadius:9))
                    .onHover { on in
                        if on { hover = i } else if hover == i { hover = nil }
                    }
                }
            }.padding(.horizontal,11)
        }
        .id(model.searchText ?? "")
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: Honeycomb.viewport.width, height:Honeycomb.viewport.height)
        .overlay {
            if results.isEmpty, model.searchText?.isEmpty == false {
                Text("未找到应用").font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var options: some View {
        Menu {
            Section("常用蜂窝") {
                Button("调整蜂窝位置…") { model.favoriteEdit = .arrange }
                    .disabled(model.favorites.count < 2)
                Button("从文件夹添加常用应用…") { model.pickApp() }
                Menu("从蜂窝移除") {
                    ForEach(model.favorites) { app in Button(app.name) { model.remove(app) } }
                }.disabled(model.favorites.isEmpty)
                Button("恢复默认蜂窝") { model.restore() }
            }
            Divider()
            Button("刷新应用和角标") { model.loadCatalog(force:true); model.refresh() }
            if model.state == .locked {
                Button("打开辅助功能设置…") { model.requestAccess() }
            }
            Divider()
            Button("退出蜂窝提醒") { NSApp.terminate(nil) }.keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis.circle").font(.system(size: 17))
                .frame(width: 22, height: 24)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden)
        .fixedSize().accessibilityLabel("管理应用和退出")
    }

    private func resetView() {
        hover = nil
        pan = .zero
        selectedSlot = nil
        moving = nil
    }

    private func editToolbar(_ edit: HiveModel.FavoriteEdit) -> some View {
        HStack(spacing: 8) {
            switch edit {
            case .arrange:
                Text("拖动或点选两个应用换位").foregroundStyle(.secondary)
                Spacer()
                Button { model.favoriteEdit = nil } label: {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 20))
                        .foregroundStyle(Color.accentColor)
                }
                .accessibilityLabel("完成换位")
            case .replace(let app):
                Image(nsImage: app.icon).resizable().frame(width: 26, height: 26)
                Text("点选要替换为「\(app.name)」的位置").lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                Button { model.favoriteEdit = nil } label: {
                    Image(systemName: "xmark.circle").font(.system(size: 18))
                }
                .accessibilityLabel("取消替换")
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .frame(height: Self.toolbarHeight)
        .onExitCommand { model.favoriteEdit = nil }
    }

    private func closeSearch() {
        searchFocused = false
        model.searchText = nil
    }

    private var searchField: some View {
        // SwiftUI still reads the field while its removal transition is running.
        let text = Binding(get: { model.searchText ?? "" }, set: {
            if model.searchText != nil { model.searchText = $0 }
        })
        return HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("搜索应用", text: text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($searchFocused)
                .onSubmit {
                    guard text.wrappedValue.contains(where: { !$0.isWhitespace }),
                          let first = model.apps.first else { return }
                    model.open(first)
                }
                .onExitCommand { closeSearch() }
                .task {
                    await Task.yield()
                    if !Task.isCancelled && model.searchText != nil { searchFocused = true }
                }
                .onDisappear { searchFocused = false }

            Button {
                if text.wrappedValue.isEmpty {
                    closeSearch()
                } else {
                    text.wrappedValue = ""
                    searchFocused = true
                }
            } label: {
                Image(systemName: text.wrappedValue.isEmpty ? "xmark" : "xmark.circle.fill")
                    .font(.system(size: text.wrappedValue.isEmpty ? 10 : 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 21, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(text.wrappedValue.isEmpty ? "关闭搜索" : "清除搜索")
        }
        .padding(.leading, 9)
        .padding(.trailing, 3)
        .frame(height: 26)
        .background(.primary.opacity(0.055), in: Capsule())
        .overlay(Capsule().strokeBorder(.primary.opacity(0.07)))
        .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .trailing)))
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Picker("排列方式", selection: $model.layout) {
                Image(systemName: "circle.hexagongrid.fill")
                    .accessibilityLabel("蜂窝")
                    .tag(PanelLayout.honeycomb)
                Image(systemName: "list.bullet")
                    .accessibilityLabel("列表")
                    .tag(PanelLayout.ordered)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .fixedSize()

            if model.layout == .ordered, model.searchText != nil {
                searchField
            } else {
                Spacer(minLength: 0)
                if model.layout == .ordered {
                    Button { model.searchText = "" } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut("f", modifiers: .command)
                    .accessibilityLabel("搜索应用")
                }
            }
            if model.layout == .honeycomb && pan != .zero {
                Button {
                    withAnimation(reducedMotion ? nil : .spring(duration: 0.32, bounce: 0.10)) {
                        resetView()
                    }
                } label: {
                    Image(systemName: "scope")
                        .font(.system(size: 16))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("回到中心")
            }
            Button { model.expand() } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("全屏蜂窝")
            options
        }
        .padding(.horizontal, 14)
        .frame(height: Self.toolbarHeight)
        .animation(reducedMotion ? nil : .easeOut(duration: 0.14), value: model.searchText != nil)
    }

    var body: some View {
        VStack(spacing: 0) {
            if let edit = model.favoriteEdit {
                editToolbar(edit)
            } else {
                toolbar
            }
            if model.layout == .ordered && model.favoriteEdit == nil {
                ordered
            } else if model.favorites.isEmpty {
                Button {
                    model.layout = .ordered
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.largeTitle)
                        .frame(width: 56, height: 56)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("前往列表，右键点应用加入蜂窝")
                .accessibilityLabel("前往列表，右键点应用加入蜂窝")
                .frame(width: Honeycomb.viewport.width, height: Honeycomb.viewport.height)
            } else {
                honeycomb(Honeycomb(count: model.favorites.count))
            }
        }
        .padding(.bottom, Self.bottomInset)
        .frame(width: Self.size.width, height: Self.size.height)
        .onChange(of: model.apps.map(\.id)) { resetView() }
        .onChange(of: model.layout) { resetView() }
        .onChange(of: model.favoriteEdit != nil) { resetView() }
        .onDisappear { resetView() }
        .hiveAlert(model)
    }
}

extension View {
    @MainActor func hiveAlert(_ model: HiveModel) -> some View {
        alert("蜂窝提醒", isPresented: Binding(
            get: { model.failure != nil },
            set: { if !$0 { model.failure = nil } }
        )) {
            Button("好", role: .cancel) { model.failure = nil }
        } message: {
            Text(model.failure ?? "")
        }
    }
}
