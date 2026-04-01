//
//  SwiftUIView.swift
//
//
//  Created by morse on 16/1/2023.
//

import IsScrolling
import KeyboardKit
import SwiftUI
import UIKit

@available(iOS 14, *)
struct HamsterAutocompleteToolbar: View {
  init(appearance: KeyboardAppearance, style: AutocompleteToolbarStyle, keyboardSize: Binding<CGSize>) {
    self.appearance = appearance as! HamsterKeyboardAppearance
    self.style = style
    self._keyboardSize = keyboardSize
  }

  let appearance: HamsterKeyboardAppearance
  let style: AutocompleteToolbarStyle
  @Binding var keyboardSize: CGSize
  @GestureState private var scrollingState = false

  @EnvironmentObject private var keyboardContext: KeyboardContext
  @EnvironmentObject private var appSettings: HamsterAppSettings
  @EnvironmentObject private var rimeContext: RimeContext
  @EnvironmentObject private var actionHandler: HamsterKeyboardActionHandler
  @StateObject private var clipboardPanelState = ClipboardPanelState()

  var foregroundColor: Color {
    guard let colorSchema = appearance.hamsterColorSchema else { return Color.standardButtonForeground(for: keyboardContext) }
    return colorSchema.candidateTextColor == .clear ? Color.standardButtonForeground(for: keyboardContext) : colorSchema.candidateTextColor
  }

  var backgroundColor: Color {
    guard let colorSchema = appearance.hamsterColorSchema else { return Color.standardDarkButtonBackground(for: keyboardContext) }
    return colorSchema.backColor == .clear ? Color.standardButtonForeground(for: keyboardContext) : colorSchema.backColor
  }

  var hasKeyboardFullAccess: Bool {
    actionHandler.hamsterKeyboardController?.hasFullAccess ?? false
  }

  // 候选栏下拉箭头
  var candidateBarView: some View {
    CandidateBarArrowButton(
      foregroundColor: foregroundColor,
      backgroundColor: backgroundColor,
      size: appSettings.candidateBarHeight,
      imageName: candidateBarButtonImageName,
      showDivider: appSettings.showDivider,
      action: {
        if appSettings.keyboardStatus == .clipboardPanel {
          withAnimation {
            appSettings.keyboardStatus = .normal
          }
          return
        }

        if appSettings.keyboardStatus == .quickSendEditor {
          withAnimation {
            appSettings.keyboardStatus = .clipboardPanel
          }
          return
        }

        if shouldShowClipboardButton {
          withAnimation {
            appSettings.keyboardStatus = .clipboardPanel
          }
          return
        }

        if rimeContext.suggestions.isEmpty {
          actionHandler.handle(.release, on: .dismissKeyboard)
          return
        }

        withAnimation {
          appSettings.keyboardStatus = appSettings.keyboardStatus == .normal ? .keyboardAreaToExpandCandidates : .normal
        }
      }
    )
    .opacity(showCandidateBarArrowButton ? 1 : 0)
  }

  var candidateBarButtonImageName: String {
    if appSettings.keyboardStatus == .clipboardPanel {
      return "chevron.up"
    }
    if shouldShowClipboardButton {
      return "doc.on.clipboard"
    }
    return appSettings.candidateBarArrowButtonImageName
  }

  // 是否显示候选栏按钮
  var showCandidateBarArrowButton: Bool {
    if appSettings.keyboardStatus == .quickSendEditor {
      return false
    }
    return appSettings.showKeyboardDismissButton || !rimeContext.suggestions.isEmpty || appSettings.keyboardStatus != .normal || shouldShowClipboardButton
  }

  // 当前条件下显示剪贴板按钮
  var shouldShowClipboardButton: Bool {
    appSettings.keyboardStatus == .normal && rimeContext.suggestions.isEmpty
  }

  // 水平候选区
  var hCandidateBar: some View {
    CandidateHStackView(appearance: appearance, style: style, suggestions: $rimeContext.suggestions, actionHandler: actionHandler)
      .padding(.leading, 2)
      .padding(.trailing, 50)
      .frame(height: appSettings.enableInputEmbeddedMode ? appSettings.candidateBarHeight : appSettings.candidateBarHeight - 10)
//      .frame(minWidth: 0, maxWidth: .infinity)
  }

  // 水平候选区 测试版
  var hCandidateBarTest: some View {
    ScrollViewReader { scrollProxy in
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHGrid(rows: [GridItem(.adaptive(minimum: 40))], spacing: 0) {
          ForEach(rimeContext.suggestions) { suggestion in
            CandidateView(
              appearance: appearance,
              style: style,
              padding: .init(top: 6, leading: 6, bottom: 6, trailing: 6),
              data: suggestion,
              actionHandler: actionHandler,
              isInScrollView: true
            )
            .id(suggestion.index)
            .padding(.horizontal, 5)
            .minimumScaleFactor(0.5)
          }
        }
      }
      .accessibilityAddTraits(.isButton)
      .padding(.trailing, 50)
      .padding(.top, 5)
      .frame(height: appSettings.enableInputEmbeddedMode ? appSettings.candidateBarHeight : appSettings.candidateBarHeight - 10)
      .frame(minWidth: 0, maxWidth: .infinity)
      .scrollStatusMonitor($actionHandler.isScrolling, monitorMode: .exclusion)
      .onChange(of: rimeContext.userInputKey, perform: { _ in
        scrollProxy.scrollTo(0)
      })
    }
  }

  // 纵向候选区
  var vCandidateBar: some View {
    CandidateVStackView(
      appearance: appearance,
      style: style,
      suggestions: $rimeContext.suggestions,
      actionHandler: actionHandler
    )
    .frame(width: keyboardSize.width - appSettings.candidateBarHeight, height: keyboardSize.height + appSettings.candidateBarHeight)
  }

  // 横向候选栏
  var horizontalCandidateBar: some View {
    VStack(alignment: .leading, spacing: 0) {
      // 拼写区域: 判断是否启用内嵌模式
      if !appSettings.enableInputEmbeddedMode {
        HStack {
          Text(rimeContext.userInputKey)
            .font(style.item.subtitleFont.font)
//            .foregroundColor(hamsterColor.hilitedTextColor.bgrColor ?? .primary)
            .foregroundColor(foregroundColor)
            .minimumScaleFactor(0.7)
          Spacer()
        }
        .padding(.leading, 5)
        .padding(.vertical, 1)
        .frame(height: 10)
      }

      hCandidateBar
    }
  }

  // 输入方案切换视图
  var switchInputSchemaView: some View {
    SelectInputSchemaView(
      appearance: appearance,
      keyboardSize: keyboardSize,
      schemas: appSettings.rimeTotalSchemas.filter { appSettings.rimeUserSelectSchema.contains($0) }
    )
    .frame(width: keyboardSize.width - appSettings.candidateBarHeight, height: keyboardSize.height + appSettings.candidateBarHeight)
  }

  // 剪贴板与快捷发送视图
  var clipboardPanelView: some View {
    ClipboardPanelView(
      panelState: clipboardPanelState,
      keyboardSize: keyboardSize,
      candidateBarHeight: appSettings.candidateBarHeight,
      foregroundColor: foregroundColor,
      showFullAccessTip: !hasKeyboardFullAccess,
      onClose: {
        withAnimation {
          appSettings.keyboardStatus = .normal
        }
      },
      onEditQuickSend: { text in
        appSettings.quickSendEditorOriginalText = text
        appSettings.quickSendEditorDraftText = text
        rimeContext.reset()
        withAnimation {
          appSettings.keyboardStatus = .quickSendEditor
        }
      },
      onSendText: { text in
        actionHandler.handle(.release, on: .custom(named: text))
        withAnimation {
          appSettings.keyboardStatus = .normal
        }
      }
    )
    .frame(width: keyboardSize.width, height: keyboardSize.height + appSettings.candidateBarHeight)
  }

  var quickSendEditorView: some View {
    let contentHeight = appSettings.quickSendEditorPanelHeight + appSettings.candidateBarHeight
    return VStack(spacing: 0) {
      QuickSendInlineEditorView(
        text: $appSettings.quickSendEditorDraftText,
        candidateBarHeight: appSettings.candidateBarHeight,
        inputCode: rimeContext.userInputKey,
        foregroundColor: foregroundColor,
        onBack: {
          appSettings.quickSendEditorOriginalText = ""
          appSettings.quickSendEditorDraftText = ""
          rimeContext.reset()
          withAnimation {
            appSettings.keyboardStatus = .clipboardPanel
          }
        },
        onSave: {
          let draft = appSettings.quickSendEditorDraftText.trimmingCharacters(in: .whitespacesAndNewlines)
          guard !draft.isEmpty else { return }
          clipboardPanelState.updateQuickSendItem(
            from: appSettings.quickSendEditorOriginalText,
            to: draft
          )
          appSettings.quickSendEditorOriginalText = ""
          appSettings.quickSendEditorDraftText = ""
          rimeContext.reset()
          withAnimation {
            appSettings.keyboardStatus = .clipboardPanel
          }
        }
      )

      horizontalCandidateBar
        .frame(height: appSettings.candidateBarHeight)
        .background(backgroundColor)

      Spacer(minLength: 0)
    }
    .frame(width: keyboardSize.width, height: contentHeight, alignment: .top)
  }

  var toolbarContainerHeight: CGFloat {
    if appSettings.keyboardStatus == .quickSendEditor {
      return appSettings.quickSendEditorPanelHeight + appSettings.candidateBarHeight
    }
    return keyboardSize.height + appSettings.candidateBarHeight
  }

  var body: some View {
    // 候选区域
    ZStack(alignment: .topLeading) {
      // 横向候选栏
      horizontalCandidateBar
        .frame(height: appSettings.candidateBarHeight)
        .opacity(appSettings.keyboardStatus == .normal ? 1 : 0)
        .offset(y: -keyboardSize.height / 2)

      // 候选区箭头
      candidateBarView
        .frame(width: appSettings.candidateBarHeight, height: appSettings.candidateBarHeight)
        .offset(x: keyboardSize.width - appSettings.candidateBarHeight, y: appSettings.keyboardStatus == .keyboardAreaToExpandCandidates ? 0 : -keyboardSize.height / 2)

      // 纵向候选栏
      if appSettings.keyboardStatus == .keyboardAreaToExpandCandidates {
        vCandidateBar
      }

      // 输入方案切换
      if appSettings.keyboardStatus == .switchInputSchema {
        switchInputSchemaView
      }

      // 剪贴板与快捷发送
      if appSettings.keyboardStatus == .clipboardPanel {
        clipboardPanelView
      }

      if appSettings.keyboardStatus == .quickSendEditor {
        quickSendEditorView
      }
    }
    .frame(width: keyboardSize.width, height: toolbarContainerHeight)
    .onAppear {
      clipboardPanelState.refreshClipboardIfNeeded()
      clipboardPanelState.refreshQuickSendItems()
    }
    .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
      clipboardPanelState.refreshClipboardIfNeeded()
      clipboardPanelState.refreshQuickSendItems()
    }
  }
}

struct AutocompleteToolbar_Previews: PreviewProvider {
  static var previews: some View {
    VStack {}
//    HamsterAutocompleteToolbar()
//      .preferredColorScheme(.dark)
//      .environmentObject(KeyboardContext.preview)
//      .environmentObject(RimeEngine.shared)
//      .environmentObject(AutocompleteContext())
//      .environmentObject(ActionCalloutContext.preview)
//      .environmentObject(InputCalloutContext.preview)
  }
}

private final class ClipboardPanelState: ObservableObject {
  @Published var clipboardItems: [String] = []
  @Published var quickSendItems: [String] = []
  @Published var selectedTab: ClipboardPanelTab = .clipboard
  @Published var hasClipboardContent: Bool = false

  private let historyKey = "keyboard.clipboard.history"
  private let quickSendKey = "keyboard.quickSend.items"
  private let suppressedClipboardValueKey = "keyboard.clipboard.suppressed.value"
  private let maxHistoryCount = 20
  private var suppressedClipboardValue: String?
  private var clipboardChangedObserver: NSObjectProtocol?

  init() {
    clipboardItems = UserDefaults.hamsterSettingsDefault.stringArray(forKey: historyKey) ?? []
    quickSendItems = UserDefaults.hamsterSettingsDefault.stringArray(forKey: quickSendKey) ?? ["收到", "好的", "谢谢", "稍后回复"]
    suppressedClipboardValue = UserDefaults.hamsterSettingsDefault.string(forKey: suppressedClipboardValueKey)
    if UserDefaults.hamsterSettingsDefault.stringArray(forKey: quickSendKey) == nil {
      UserDefaults.hamsterSettingsDefault.set(quickSendItems, forKey: quickSendKey)
    }
    refreshClipboardIfNeeded()

    clipboardChangedObserver = NotificationCenter.default.addObserver(
      forName: UIPasteboard.changedNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.refreshClipboardIfNeeded()
    }
  }

  deinit {
    if let clipboardChangedObserver {
      NotificationCenter.default.removeObserver(clipboardChangedObserver)
    }
  }

  func refreshClipboardIfNeeded() {
    let pasteboard = UIPasteboard.general
    let value = pasteboard.string?.trimmingCharacters(in: .whitespacesAndNewlines)
    let hasReadableString = !(value?.isEmpty ?? true)
    hasClipboardContent = hasReadableString || pasteboard.hasStrings

    guard let value, !value.isEmpty else {
      return
    }

    if let suppressedClipboardValue, suppressedClipboardValue == value {
      return
    }

    // 剪贴板内容发生变化后，解除抑制，允许新内容进入列表
    if let suppressedClipboardValue, suppressedClipboardValue != value {
      self.suppressedClipboardValue = nil
      UserDefaults.hamsterSettingsDefault.removeObject(forKey: suppressedClipboardValueKey)
    }

    if clipboardItems.first == value {
      return
    }

    clipboardItems.removeAll { $0 == value }
    clipboardItems.insert(value, at: 0)
    if clipboardItems.count > maxHistoryCount {
      clipboardItems = Array(clipboardItems.prefix(maxHistoryCount))
    }
    UserDefaults.hamsterSettingsDefault.set(clipboardItems, forKey: historyKey)
  }

  func clearClipboardHistory() {
    clipboardItems = []
    UserDefaults.hamsterSettingsDefault.set(clipboardItems, forKey: historyKey)
  }

  func addQuickSendItem(_ text: String) {
    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return }
    quickSendItems.removeAll { $0 == value }
    quickSendItems.insert(value, at: 0)
    quickSendItems = Array(quickSendItems.prefix(maxHistoryCount))
    UserDefaults.hamsterSettingsDefault.set(quickSendItems, forKey: quickSendKey)
  }

  func removeClipboardItem(_ text: String) {
    clipboardItems.removeAll { $0 == text }
    UserDefaults.hamsterSettingsDefault.set(clipboardItems, forKey: historyKey)
    if UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines) == text {
      suppressedClipboardValue = text
      UserDefaults.hamsterSettingsDefault.set(text, forKey: suppressedClipboardValueKey)
    }
  }

  func moveQuickSendItemToTop(_ text: String) {
    quickSendItems.removeAll { $0 == text }
    quickSendItems.insert(text, at: 0)
    UserDefaults.hamsterSettingsDefault.set(quickSendItems, forKey: quickSendKey)
  }

  func removeQuickSendItem(_ text: String) {
    quickSendItems.removeAll { $0 == text }
    UserDefaults.hamsterSettingsDefault.set(quickSendItems, forKey: quickSendKey)
  }

  func updateQuickSendItem(from oldText: String, to newText: String) {
    let value = newText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return }
    guard let idx = quickSendItems.firstIndex(of: oldText) else { return }
    quickSendItems.removeAll { $0 == value }
    if idx <= quickSendItems.count {
      quickSendItems.insert(value, at: idx)
    } else {
      quickSendItems.append(value)
    }
    UserDefaults.hamsterSettingsDefault.set(quickSendItems, forKey: quickSendKey)
  }

  func refreshQuickSendItems() {
    quickSendItems = UserDefaults.hamsterSettingsDefault.stringArray(forKey: quickSendKey) ?? quickSendItems
  }
}

private enum ClipboardPanelTab: String, CaseIterable, Identifiable {
  case clipboard = "剪贴板"
  case quickSend = "快捷发送"

  var id: String { rawValue }
}

private struct ClipboardPanelView: View {
  @ObservedObject var panelState: ClipboardPanelState
  let keyboardSize: CGSize
  let candidateBarHeight: CGFloat
  let foregroundColor: Color
  let showFullAccessTip: Bool
  let onClose: () -> Void
  let onEditQuickSend: (String) -> Void
  let onSendText: (String) -> Void
  @State private var selectingText: String?
  var currentItems: [String] {
    panelState.selectedTab == .clipboard ? panelState.clipboardItems : panelState.quickSendItems
  }

  var body: some View {
    ZStack(alignment: .top) {
      TopRoundedRectangle(radius: 12)
        .fill(Color(.systemBackground))

      Group {
        if let selectingText {
          SelectWordsView(
            sourceText: selectingText,
            foregroundColor: foregroundColor,
            onBack: { self.selectingText = nil },
            onInsert: { text in
              onSendText(text)
              self.selectingText = nil
            }
          )
        } else {
          VStack(spacing: 0) {
            header
            if showFullAccessTip {
              HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                  .font(.system(size: 13))
                  .foregroundColor(.accentColor)

                Text("系统设置-App-RWKV输入法-键盘-允许完全访问")
                  .font(.system(size: 12))
                  .foregroundColor(.secondary)
                  .multilineTextAlignment(.leading)

                Spacer(minLength: 0)
              }
              .padding(.horizontal, 10)
              .padding(.vertical, 8)
              .background(Color(.tertiarySystemBackground))
              .overlay(
                RoundedRectangle(cornerRadius: 10)
                  .stroke(Color(.separator).opacity(0.35), lineWidth: 0.5)
              )
              .cornerRadius(10)
              .padding(.horizontal, 10)
              .padding(.bottom, 6)
            }
            listView
            Spacer(minLength: 0)
          }
          .padding(.top, 5)
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
  }

  private var header: some View {
    HStack(spacing: 8) {
      Button(action: onClose) {
        Image(systemName: "arrow.left")
          .foregroundColor(foregroundColor)
          .frame(width: 28, height: 28)
      }

      Picker("", selection: $panelState.selectedTab) {
        ForEach(ClipboardPanelTab.allCases) { tab in
          Text(tab.rawValue).tag(tab)
        }
      }
      .pickerStyle(.segmented)
    }
    .padding(.horizontal, 8)
    .padding(.top, 0)
    .padding(.bottom, 6)
  }

  private var listView: some View {
    ScrollView {
      LazyVStack(spacing: 0) {
        ForEach(Array(currentItems.enumerated()), id: \.offset) { _, item in
          HStack(spacing: 8) {
            Button(action: {
              onSendText(item)
            }) {
              Text(item)
                .foregroundColor(.primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            if panelState.selectedTab == .clipboard {
              Menu {
                Button("快捷发送") {
                  panelState.addQuickSendItem(item)
                }
                Button("选词") {
                  selectingText = item
                }
                Button(action: {
                  panelState.removeClipboardItem(item)
                }) {
                  Text("删除").foregroundColor(.red)
                }
              } label: {
                Image(systemName: "ellipsis")
                  .font(.system(size: 18, weight: .semibold))
                  .foregroundColor(.primary)
                  .frame(width: 28, height: 28, alignment: .trailing)
              }
              .buttonStyle(.plain)
            } else if panelState.selectedTab == .quickSend {
              Menu {
                Button("置顶") {
                  panelState.moveQuickSendItemToTop(item)
                }
                Button("编辑") {
                  onEditQuickSend(item)
                }
                Button(action: {
                  panelState.removeQuickSendItem(item)
                }) {
                  Text("删除").foregroundColor(.red)
                }
              } label: {
                Image(systemName: "ellipsis")
                  .font(.system(size: 18, weight: .semibold))
                  .foregroundColor(.primary)
                  .frame(width: 28, height: 28, alignment: .trailing)
              }
              .buttonStyle(.plain)
            }
          }
          .padding(.horizontal, 10)
          .padding(.vertical, 12)
          .background(Color(.secondarySystemBackground))
          .cornerRadius(8)
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
          .padding(.horizontal, 8)
          .padding(.vertical, 4)
        }
      }
    }
  }
}

private struct TopRoundedRectangle: Shape {
  let radius: CGFloat

  func path(in rect: CGRect) -> Path {
    let path = UIBezierPath(
      roundedRect: rect,
      byRoundingCorners: [.topLeft, .topRight],
      cornerRadii: CGSize(width: radius, height: radius)
    )
    return Path(path.cgPath)
  }
}

private struct SelectWordsView: View {
  let sourceText: String
  let foregroundColor: Color
  let onBack: () -> Void
  let onInsert: (String) -> Void

  @State private var searchKeyword: String = ""
  @State private var showSearchField = false
  @State private var selectedIndices: Set<Int> = []

  private var tokens: [String] {
    sourceText
      .map { String($0) }
      .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
  }

  private var filteredIndices: [Int] {
    if searchKeyword.isEmpty {
      return Array(tokens.indices)
    }
    return tokens.indices.filter { tokens[$0].localizedCaseInsensitiveContains(searchKeyword) }
  }

  private var selectedText: String {
    selectedIndices.sorted().map { tokens[$0] }.joined()
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Button(action: onBack) {
          Image(systemName: "arrow.left")
            .foregroundColor(foregroundColor)
            .frame(width: 28, height: 28)
        }

        Text("滑动选词")
          .font(.headline)
          .frame(maxWidth: .infinity, alignment: .center)

        Button("搜索") {
          showSearchField.toggle()
        }
        .foregroundColor(foregroundColor)
      }
      .padding(.horizontal, 8)
      .padding(.vertical, 8)

      if showSearchField {
        TextField("输入关键字", text: $searchKeyword)
          .textFieldStyle(.roundedBorder)
          .padding(.horizontal, 8)
          .padding(.bottom, 8)
      }

      SelectableTokenGridView(
        tokens: tokens,
        displayIndices: filteredIndices,
        selectedIndices: $selectedIndices
      )

      Button(action: {
        let text = selectedText
        guard !text.isEmpty else { return }
        onInsert(text)
      }) {
        Text(selectedText.isEmpty ? "插入选中" : "插入选中: \(selectedText)")
          .frame(maxWidth: .infinity)
          .padding(.vertical, 12)
          .background(Color(.secondarySystemBackground))
          .cornerRadius(10)
      }
      .buttonStyle(.plain)
      .padding(8)
    }
  }
}

private struct SelectableTokenGridView: View {
  let tokens: [String]
  let displayIndices: [Int]
  @Binding var selectedIndices: Set<Int>
  @State private var toggledIndicesInCurrentDrag: Set<Int> = []
  @State private var itemFrames: [Int: CGRect] = [:]

  private let minCellWidth: CGFloat = 34
  private let cellHeight: CGFloat = 36
  private let spacing: CGFloat = 8

  private func toggleSelection(for absoluteIndex: Int) {
    if selectedIndices.contains(absoluteIndex) {
      selectedIndices.remove(absoluteIndex)
    } else {
      selectedIndices.insert(absoluteIndex)
    }
  }

  private func handleDrag(at location: CGPoint) {
    guard let absoluteIndex = itemFrames.first(where: { _, frame in frame.contains(location) })?.key else { return }
    guard !toggledIndicesInCurrentDrag.contains(absoluteIndex) else { return }
    toggleSelection(for: absoluteIndex)
    toggledIndicesInCurrentDrag.insert(absoluteIndex)
  }

  var body: some View {
    GeometryReader { proxy in
      let columns = max(Int((proxy.size.width + spacing) / (minCellWidth + spacing)), 1)
      let totalSpacing = CGFloat(columns - 1) * spacing
      let cellWidth = max(minCellWidth, floor((proxy.size.width - totalSpacing) / CGFloat(columns)))
      let rows = Int(ceil(Double(displayIndices.count) / Double(columns)))

      ScrollView {
        VStack(spacing: spacing) {
          ForEach(0 ..< rows, id: \.self) { row in
            HStack(spacing: spacing) {
              ForEach(0 ..< columns, id: \.self) { col in
                let i = row * columns + col
                if i < displayIndices.count {
                  let absoluteIndex = displayIndices[i]
                  Text(tokens[absoluteIndex])
                    .font(.system(size: 20))
                    .frame(width: cellWidth, height: cellHeight)
                    .background(selectedIndices.contains(absoluteIndex) ? Color.accentColor.opacity(0.25) : Color(.secondarySystemBackground))
                    .cornerRadius(8)
                    .contentShape(Rectangle())
                    .onTapGesture {
                      toggleSelection(for: absoluteIndex)
                    }
                    .background(
                      GeometryReader { itemProxy in
                        Color.clear.preference(
                          key: SelectableTokenGridItemFrameKey.self,
                          value: [absoluteIndex: itemProxy.frame(in: .named("selectable-token-scroll"))]
                        )
                      }
                    )
                } else {
                  Color.clear
                    .frame(width: cellWidth, height: cellHeight)
                }
              }
            }
          }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
      }
      .coordinateSpace(name: "selectable-token-scroll")
      .onPreferenceChange(SelectableTokenGridItemFrameKey.self) { value in
        itemFrames = value
      }
      .contentShape(Rectangle())
      .gesture(
        LongPressGesture(minimumDuration: 0.15)
          .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("selectable-token-scroll")))
          .onChanged { value in
            switch value {
            case .first(true):
              toggledIndicesInCurrentDrag.removeAll()
            case .second(true, let drag?):
              handleDrag(at: drag.location)
            default:
              break
            }
          }
          .onEnded { _ in
            toggledIndicesInCurrentDrag.removeAll()
          }
      )
    }
  }
}

private struct QuickSendInlineEditorView: View {
  @Binding var text: String
  let candidateBarHeight: CGFloat
  let inputCode: String
  let foregroundColor: Color
  let onBack: () -> Void
  let onSave: () -> Void

  private var panelHeight: CGFloat {
    max(candidateBarHeight + 140, 190)
  }

  var body: some View {
    TopRoundedRectangle(radius: 12)
      .fill(Color(.systemBackground))
      .overlay(editorContent, alignment: .top)
      .frame(height: panelHeight, alignment: .top)
  }

  private var editorContent: some View {
    VStack(spacing: 8) {
      HStack(spacing: 8) {
        Button(action: onBack) {
          Image(systemName: "xmark")
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(foregroundColor)
            .frame(width: 36, height: 36)
            .background(Color(.secondarySystemBackground))
            .clipShape(Circle())
        }

        Text("添加快捷发送")
          .font(.headline)
          .frame(maxWidth: .infinity, alignment: .center)

        Button("完成") {
          onSave()
        }
        .foregroundColor(foregroundColor)
        .frame(minWidth: 36)
      }

      VStack(spacing: 0) {
        ScrollView(.vertical, showsIndicators: false) {
          Text(text.isEmpty ? "使用下方键盘输入快捷发送内容" : text)
            .foregroundColor(text.isEmpty ? Color.secondary : Color.primary)
            .font(.system(size: 18))
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 12)
        }

        Divider()

        HStack(spacing: 8) {
          Text(inputCode.isEmpty ? "使用下方键盘继续输入" : "输入码为 \"\(inputCode)\"")
            .foregroundColor(.secondary)
            .font(.system(size: 15))
            .lineLimit(1)

          Spacer()

          if !inputCode.isEmpty {
            Text("选词")
              .foregroundColor(foregroundColor)
              .font(.system(size: 15, weight: .medium))
          }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
      }
      .background(Color(.secondarySystemBackground))
      .cornerRadius(16)
    }
    .padding(.horizontal, 12)
    .padding(.top, 4)
    .padding(.bottom, 6)
  }
}

private struct AutoFocusTextView: UIViewRepresentable {
  @Binding var text: String
  var shouldAutoFocus: Bool = true

  func makeCoordinator() -> Coordinator {
    Coordinator(text: $text)
  }

  func makeUIView(context: Context) -> UITextView {
    let textView = UITextView()
    textView.backgroundColor = .clear
    textView.font = .systemFont(ofSize: 17)
    textView.delegate = context.coordinator
    textView.text = text
    textView.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
    textView.autocorrectionType = .default
    textView.autocapitalizationType = .sentences

    if shouldAutoFocus {
      DispatchQueue.main.async {
        textView.becomeFirstResponder()
      }
    }

    return textView
  }

  func updateUIView(_ uiView: UITextView, context: Context) {
    if uiView.text != text {
      uiView.text = text
    }

    if shouldAutoFocus, !uiView.isFirstResponder {
      DispatchQueue.main.async {
        uiView.becomeFirstResponder()
      }
    }
  }

  final class Coordinator: NSObject, UITextViewDelegate {
    @Binding var text: String

    init(text: Binding<String>) {
      _text = text
    }

    func textViewDidChange(_ textView: UITextView) {
      text = textView.text
    }
  }
}

private struct SelectableTokenGridItemFrameKey: PreferenceKey {
  static var defaultValue: [Int: CGRect] = [:]

  static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
    value.merge(nextValue(), uniquingKeysWith: { _, new in new })
  }
}
