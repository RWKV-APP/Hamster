import Foundation
import UIKit

enum AppConstants {
  // AppGroup ID
  static let appGroupName = "group.com.rwkvos.app.Hamster"
  // iCloud ID
  static let iCloudID = "iCloud.com.rwkvos.app.Hamster"
  
  // keyboard Bundle ID
  static let keyboardBundleID = "com.rwkvos.app.Hamster.HamsterKeyboard"
  
  // TODO: 系统添加键盘URL
  static let addKeyboardPath = "app-settings:root=General&path=Keyboard/KEYBOARDS"

  // 与Squirrel.app保持一致
  // 预先构建的数据目录中
  static let rimeSharedSupportPathName = "SharedSupport"
  static let rimeUserPathName = "Rime"
  static let inputSchemaZipFile = "SharedSupport.zip"

  // 注意: 此值需要与info.plist中的参数保持一致
  static let appURL = "hamster://com.rwkvos.app.Hamster"
  static let quickSendEditURL = "hamster://com.rwkvos.app.Hamster/quick-send/edit"
  static let quickSendItemsKey = "keyboard.quickSend.items"
  static let quickSendEditOriginalKey = "keyboard.quickSend.edit.original"
  static let quickSendEditDraftKey = "keyboard.quickSend.edit.draft"

  // 应用日志文件URL
  static let logFileURL = FileManager.default
    .containerURL(forSecurityApplicationGroupIdentifier: AppConstants.appGroupName)!
    .appendingPathComponent("HamsterApp.log")
}
