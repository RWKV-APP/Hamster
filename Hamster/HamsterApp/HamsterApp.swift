//
//  HamsterApp.swift
//  Hamster
//
//  Created by morse on 10/1/2023.
//

import Combine
import LibrimeKit
import Plist
import ProgressHUD
import SwiftUI
import SwiftyBeaver
import ZIPFoundation

@main
@available(iOS 14, *)
struct HamsterApp: App {
  var appSettings = HamsterAppSettings()
  var rimeContext = RimeContext()
  @State var cancelable = Set<AnyCancellable>()
  @State var launchScreenState = true
  @State var showError: Bool = false
  @State var err: Error?
  @State var loadingMessage: String = ""
  @State var isLoading = false
  @State var metadataProvider: MetadataProvider?
  @State private var quickSendEditorRequest: QuickSendEditorRequest?

  var body: some Scene {
    WindowGroup {
      ZStack {
        Color.clear
          .alert(isPresented: $showError) {
            Alert(
              title: Text("\(err?.localizedDescription ?? "")"),
              dismissButton: .cancel {
                err = nil
                // 异常初始化后跳转主界面
                launchScreenState = false
              }
            )
          }

        if launchScreenState {
          LaunchScreen(loadingMessage: $loadingMessage)
        } else {
          TabView {
            Navigation {
              ShortcutSettingsView(
                rimeViewModel: RIMEViewModel(rimeContext: rimeContext, appSettings: appSettings),
                cells: ShortcutSettingsView.createCells(cellWidth: 160, cellHeight: 100, appSettings: appSettings)
              )
              .navigationBarTitleDisplayMode(.inline)
              .navigationTitle(Text("快捷设置"))
              .toolbar { ToolbarItem(placement: .principal) { toolbarView } }
            }
            .tabItem {
              VStack {
                Image(systemName: "house.fill")
                Text("快捷设置")
              }
            }
            .tag(0)

            Navigation {
              AdvancedSettingsView()
                .navigationBarTitleDisplayMode(.inline)
                .navigationTitle(Text("其他设置"))
                .toolbar { ToolbarItem(placement: .principal) { toolbarView } }
            }
            .tabItem {
              Image(systemName: "gear")
              Text("其他设置")
            }
            .tag(1)
          }
          .tabViewStyle(.automatic)
        }
      }
      .onOpenURL(perform: openURL)
      .sheet(item: $quickSendEditorRequest) { request in
        QuickSendEditorView(request: request) {
          quickSendEditorRequest = nil
        }
      }
      .onAppear(perform: appLoadData)
      .onDisappear {
        metadataProvider = nil
      }
      .customHud(isShow: $isLoading, message: $loadingMessage)
      .environmentObject(appSettings)
      .environmentObject(rimeContext)
    }
  }

  var toolbarView: some View {
    VStack {
      HStack {
        Image("rwkvimelogo")
          .resizable()
          .scaledToFill()
          .frame(width: 25, height: 25)
          .padding(.all, 5)
          .background(
            RoundedRectangle(cornerRadius: 5)
              .stroke(Color.gray.opacity(0.5), lineWidth: 1)
          )
        Text("RWKV输入法")

        Spacer()
      }
    }
  }

  func showLoadingMessage(_ message: String) {
    withMainAsync {
      self.loadingMessage = message
    }
  }

  func withMainAsync(_ asyncFunc: @escaping () -> Void) {
    DispatchQueue.main.async(execute: DispatchWorkItem(block: asyncFunc))
  }

  // App加载数据
  func appLoadData() {
    appSettings.$enableAppleCloud
      .receive(on: DispatchQueue.main)
      .sink {
        if $0 {
          Logger.shared.log.info("apple cloud MetadataProvider create.")
          self.metadataProvider = MetadataProvider()
        } else {
          self.metadataProvider = nil
        }
      }
      .store(in: &cancelable)

    DispatchQueue.global().async {
      let traits = Rime.createTraits(
        sharedSupportDir: RimeContext.sandboxSharedSupportDirectory.path,
        userDataDir: RimeContext.sandboxUserDataDirectory.path
      )

      // 检测应用是否首次加载
      if appSettings.isFirstLaunch {
        showLoadingMessage("初次启动，需要编译输入方案，请耐心等待……")

        DispatchQueue.main.async {
          // 加载系统默认配置上下滑动符号
          appSettings.keyboardSwipeGestureSymbol = Plist.defaultAction
        }

        // RIME首次启动需要先初始化输入方案
        do {
          try RimeContext.initSandboxSharedSupportDirectory(override: true)
          try RimeContext.initSandboxUserDataDirectory(override: true)
        } catch {
          Logger.shared.log.error("rime init file directory error: \(error), \(error.localizedDescription)")
          withMainAsync {
            showError = true
            err = error
          }
        }

        DispatchQueue.main.async {
          appSettings.rimeNeedOverrideUserDataDirectory = true
          showLoadingMessage("方案部署中，请耐心等待……")
        }

        // 方案部署
        let deployHandled = Rime.shared.deploy(traits)
        Logger.shared.log.debug("rimeEngine deploy handled \(deployHandled)")

        // 部署后将方案copy至AppGroup下供keyboard使用
        try? RimeContext.syncSandboxSharedSupportDirectoryToApGroup(override: true)
        try? RimeContext.syncSandboxUserDataDirectoryToApGroup(override: true)

        DispatchQueue.main.async {
          let resetHandled = appSettings.resetRimeParameter()
          Logger.shared.log.debug("rimeEngine resetRimeParameter \(resetHandled)")
          
          // 确保输入方案已设置
          if appSettings.rimeInputSchema.isEmpty && !appSettings.rimeTotalSchemas.isEmpty {
            appSettings.rimeInputSchema = appSettings.rimeTotalSchemas[0].schemaId
            Logger.shared.log.debug("Set default rimeInputSchema to \(appSettings.rimeInputSchema)")
          }
          
          appSettings.rimeNeedOverrideUserDataDirectory = true
          appSettings.isFirstLaunch = false
        }
      }

      // PATCH: 1.6.8 将方案路径改为应用的 Sandbox 下
      do {
        if !FileManager.default.fileExists(atPath: RimeContext.sandboxUserDataDirectory.path) {
          try RimeContext.syncAppGroupSharedSupportDirectoryToSandbox()
          try RimeContext.syncAppGroupUserDataDirectoryToSandbox()
        }
      } catch {
        Logger.shared.log.error("copy appGroup inputSchema error: \(error), \(error.localizedDescription)")
      }

      // 启动屏延迟
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
        launchScreenState = false
      }
    }
  }

  // 外部调用App
  func openURL(_ url: URL) {
    Logger.shared.log.info("open url: \(url)")

    if url.absoluteString.hasPrefix(AppConstants.quickSendEditURL) {
      let defaults = UserDefaults.hamsterSettingsDefault
      let original = defaults.string(forKey: AppConstants.quickSendEditOriginalKey) ?? ""
      let draft = defaults.string(forKey: AppConstants.quickSendEditDraftKey) ?? original
      quickSendEditorRequest = QuickSendEditorRequest(originalText: original, draftText: draft)
      return
    }

    if url.pathExtension.lowercased() == "zip" {
      // Loading: 开启加载页面
      ProgressHUD.show("Zip文件解析中...", interaction: false)
      DispatchQueue.global().async {
        let fm = FileManager.default
        do {
          let (handled, zipErr) = try fm.unzip(url, dst: RimeContext.sandboxUserDataDirectory)
          if !handled {
            ProgressHUD.showError("Zip文件解析失败。\(zipErr?.localizedDescription ?? "")", delay: 1.5)
            return
          }
        } catch {
          // 处理错误
          Logger.shared.log.error("zip \(error)")
          ProgressHUD.showError("Zip文件解析失败。\(error.localizedDescription)", delay: 1.5)
          return
        }

        ProgressHUD.show("方案部署中……", interaction: false)

        Rime.shared.shutdown()
        let traits = Rime.createTraits(
          sharedSupportDir: RimeContext.sandboxSharedSupportDirectory.path,
          userDataDir: RimeContext.sandboxUserDataDirectory.path
        )
        let deployHandled = Rime.shared.deploy(traits)
        Logger.shared.log.debug("rimeEngine deploy handled \(deployHandled)")

        DispatchQueue.main.async {
          let restHandled = appSettings.resetRimeParameter()
          Logger.shared.log.debug("rimeEngine resetInputSchemaHandled handled \(restHandled)")
        }

        // 将 App 沙箱 UserData 目录复制到 AppGroup 目录下供键盘使用
        try? RimeContext.syncSandboxUserDataDirectoryToApGroup(override: true)

        ProgressHUD.showSuccess("Zip文件导入成功", interaction: false, delay: 1.5)
      }
    }
  }
}

private struct QuickSendEditorRequest: Identifiable {
  let id = UUID()
  let originalText: String
  let draftText: String
}

private struct QuickSendEditorView: View {
  let request: QuickSendEditorRequest
  let onClose: () -> Void
  @State private var text: String

  init(request: QuickSendEditorRequest, onClose: @escaping () -> Void) {
    self.request = request
    self.onClose = onClose
    _text = State(initialValue: request.draftText)
  }

  var body: some View {
    NavigationView {
      AppAutoFocusTextView(text: $text)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle("编辑快捷发送")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("取消", action: onClose)
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("保存") {
              save()
              onClose()
            }
          }
        }
    }
  }

  private func save() {
    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return }

    let defaults = UserDefaults.hamsterSettingsDefault
    var items = defaults.stringArray(forKey: AppConstants.quickSendItemsKey) ?? []
    if let index = items.firstIndex(of: request.originalText) {
      items.removeAll { $0 == value }
      items[index] = value
    } else {
      items.removeAll { $0 == value }
      items.insert(value, at: 0)
    }

    defaults.set(items, forKey: AppConstants.quickSendItemsKey)
    defaults.removeObject(forKey: AppConstants.quickSendEditOriginalKey)
    defaults.removeObject(forKey: AppConstants.quickSendEditDraftKey)
  }
}

private struct AppAutoFocusTextView: UIViewRepresentable {
  @Binding var text: String

  func makeCoordinator() -> Coordinator {
    Coordinator(text: $text)
  }

  func makeUIView(context: Context) -> UITextView {
    let textView = UITextView()
    textView.backgroundColor = .clear
    textView.font = .systemFont(ofSize: 17)
    textView.delegate = context.coordinator
    textView.text = text
    textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)

    DispatchQueue.main.async {
      textView.becomeFirstResponder()
    }

    return textView
  }

  func updateUIView(_ uiView: UITextView, context: Context) {
    if uiView.text != text {
      uiView.text = text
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
