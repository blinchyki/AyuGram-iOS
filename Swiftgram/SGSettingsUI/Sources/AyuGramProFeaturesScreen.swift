import Foundation
import UIKit
import Display
import SwiftSignalKit
import AccountContext
import TelegramPresentationData
import PresentationDataUtils
import ItemListUI
import SGItemListUI
import SGSimpleSettings
import SGStrings

private enum AyuProSection: Int32 {
    case doubleBottom, spyMode, translate, voiceChanger, gravityUI, duckMode, antiDelete, chatLock, scheduler, themes, folders, scripts, ayuSync, passport, privacy, advancedPrivacy, media, notifications, chatEnhancements, performance, developer
}

private enum AyuProToggle: Equatable {
    case doubleBottom, spyMode, autoTranslate, voiceChanger, gravityUI, duckMode, antiDelete, antiEdit, chatLock, scheduler, customTheme, advancedFolders, userScripts, ayuSync, passport, advancedPrivacy, mediaTools, notificationCenter, chatEnhancements, performanceMode, developerMode
}

private enum AyuProLink: Equatable {
    case doubleBottomSettings, spyModeSettings, translateSettings, voiceChangerSettings, gravityUISettings, duckModeSettings, antiDeleteSettings, chatLockSettings, schedulerSettings, themeDesigner, folderDesigner, scriptManager, ayuSyncSettings, passportManager, privacySettings, mediaToolsSettings, notificationSettings, chatEnhancementSettings, performanceSettings, developerSettings
    case page(AyuProPage)
}

private enum AyuProPage: Equatable {
    case main, privacy, tools, sync, advanced, developer

    var sections: [AyuProSection] {
        switch self {
        case .main:
            return [.doubleBottom, .spyMode, .translate, .voiceChanger, .gravityUI, .duckMode]
        case .privacy:
            return [.antiDelete, .chatLock, .advancedPrivacy]
        case .tools:
            return [.scheduler, .themes, .folders, .scripts, .media, .notifications, .chatEnhancements]
        case .sync:
            return [.ayuSync, .passport]
        case .advanced:
            return [.performance]
        case .developer:
            return [.developer]
        }
    }

    var titleKey: String {
        switch self {
        case .main: return "Ayu.Pro.Main"
        case .privacy: return "Ayu.Pro.Privacy"
        case .tools: return "Ayu.Pro.Tools"
        case .sync: return "Ayu.Pro.Sync"
        case .advanced: return "Ayu.Pro.Advanced"
        case .developer: return "Ayu.Pro.Developer"
        }
    }

    static let subpages: [AyuProPage] = [.privacy, .tools, .sync, .advanced, .developer]
}

private final class AyuProArguments {
    let toggle: (AyuProToggle, Bool) -> Void
    let open: (AyuProLink) -> Void

    init(toggle: @escaping (AyuProToggle, Bool) -> Void, open: @escaping (AyuProLink) -> Void) {
        self.toggle = toggle
        self.open = open
    }
}

private enum AyuProEntry: ItemListNodeEntry {
    case header(id: Int, section: AyuProSection, text: String)
    case toggle(id: Int, section: AyuProSection, key: AyuProToggle, symbol: String, tint: AyuScreenTint, title: String, subtitle: String?, value: Bool, enabled: Bool)
    case link(id: Int, section: AyuProSection, link: AyuProLink, symbol: String, tint: AyuScreenTint, title: String, label: String)
    case footer(id: Int, section: AyuProSection, text: String)

    var section: ItemListSectionId {
        switch self {
        case let .header(_, section, _), let .footer(_, section, _):
            return section.rawValue
        case let .toggle(_, section, _, _, _, _, _, _, _):
            return section.rawValue
        case let .link(_, section, _, _, _, _, _):
            return section.rawValue
        }
    }

    var stableId: Int {
        switch self {
        case let .header(id, _, _), let .footer(id, _, _):
            return id
        case let .toggle(id, _, _, _, _, _, _, _, _):
            return id
        case let .link(id, _, _, _, _, _, _):
            return id
        }
    }

    static func <(lhs: AyuProEntry, rhs: AyuProEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! AyuProArguments
        switch self {
        case let .header(_, _, text):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: text, sectionId: self.section)
        case let .toggle(_, _, key, symbol, tint, title, subtitle, value, enabled):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, icon: ayuGramRowIcon(symbol, color: tint.color), title: title, text: subtitle, value: value, enabled: enabled, maximumNumberOfLines: 0, sectionId: self.section, style: .blocks, updated: { value in
                arguments.toggle(key, value)
            })
        case let .link(_, _, link, symbol, tint, title, label):
            let special: UIImage?
            switch link {
            case .themeDesigner:
                special = ayuGramFittedRowImage(UIImage(systemName: "paintbrush.fill"))
            case .folderDesigner:
                special = ayuGramFittedRowImage(UIImage(systemName: "folder.fill"))
            case .scriptManager:
                special = ayuGramFittedRowImage(PresentationResourcesSettings.settings)
            case .passportManager:
                special = ayuGramFittedRowImage(PresentationResourcesSettings.passport)
            default:
                special = nil
            }
            let icon = special ?? ayuGramRowIcon(symbol, color: tint.color)
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, icon: icon, title: title, label: label, sectionId: self.section, style: .blocks, action: {
                arguments.open(link)
            })
        case let .footer(_, _, text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        }
    }
}

private func ayuProEntries(page: AyuProPage, data: PresentationData, pro: AyuGramProFeatureFlags) -> [AyuProEntry] {
    let all = ayuProAllEntries(data: data, pro: pro)
    let sections = Set(page.sections.map { $0.rawValue })
    return all.filter { sections.contains($0.section) }
}

private func ayuProAllEntries(data: PresentationData, pro: AyuGramProFeatureFlags) -> [AyuProEntry] {
    let locale = data.strings.baseLanguageCode
    func s(_ key: String) -> String {
        return i18n(key, locale)
    }
    var entries: [AyuProEntry] = []

    // Main page links
    let pageItems: [(AyuProPage, String, AyuScreenTint, String)] = [
        (AyuProPage.privacy, "lock.shield.fill", AyuScreenTint.green, ""),
        (AyuProPage.tools, "wrench.and.screwdriver.fill", AyuScreenTint.orange, ""),
        (AyuProPage.sync, "icloud.and.arrow.up.fill", AyuScreenTint.blue, ""),
        (AyuProPage.advanced, "gearshape.2.fill", AyuScreenTint.purple, ""),
        (AyuProPage.developer, "hammer.fill", AyuScreenTint.gray, "")
    ]
    for (index, item) in pageItems.enumerated() {
        entries.append(.link(id: 10 + index, section: .doubleBottom, link: .page(item.0), symbol: item.1, tint: item.2, title: s(item.0.titleKey), label: item.3))
    }

    // Double Bottom
    entries.append(.header(id: 100, section: .doubleBottom, text: s("Ayu.Pro.DoubleBottom")))
    entries.append(.toggle(id: 110, section: .doubleBottom, key: .doubleBottom, symbol: "square.on.square.dashed", tint: .purple, title: s("Ayu.Pro.DoubleBottom.Enable"), subtitle: s("Ayu.Pro.DoubleBottom.Info"), value: pro.doubleBottomEnabled, enabled: true))
    entries.append(.link(id: 120, section: .doubleBottom, link: .doubleBottomSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.DoubleBottom.Settings"), label: ""))
    entries.append(.footer(id: 130, section: .doubleBottom, text: s("Ayu.Pro.DoubleBottom.Footer")))

    // Spy Mode
    entries.append(.header(id: 200, section: .spyMode, text: s("Ayu.Pro.SpyMode")))
    entries.append(.toggle(id: 210, section: .spyMode, key: .spyMode, symbol: "eye.slash.fill", tint: .indigo, title: s("Ayu.Pro.SpyMode.Enable"), subtitle: s("Ayu.Pro.SpyMode.Info"), value: pro.spyModeEnabled, enabled: true))
    entries.append(.link(id: 220, section: .spyMode, link: .spyModeSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.SpyMode.Settings"), label: ""))
    entries.append(.footer(id: 230, section: .spyMode, text: s("Ayu.Pro.SpyMode.Footer")))

    // Auto-Translate
    entries.append(.header(id: 300, section: .translate, text: s("Ayu.Pro.Translate")))
    entries.append(.toggle(id: 310, section: .translate, key: .autoTranslate, symbol: "translate", tint: .teal, title: s("Ayu.Pro.Translate.Enable"), subtitle: s("Ayu.Pro.Translate.Info"), value: pro.autoTranslateEnabled, enabled: true))
    entries.append(.link(id: 320, section: .translate, link: .translateSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Translate.Settings"), label: pro.autoTranslateProvider.capitalized))
    entries.append(.footer(id: 330, section: .translate, text: s("Ayu.Pro.Translate.Footer")))

    // Voice Changer
    entries.append(.header(id: 400, section: .voiceChanger, text: s("Ayu.Pro.VoiceChanger")))
    entries.append(.toggle(id: 410, section: .voiceChanger, key: .voiceChanger, symbol: "waveform.circle.fill", tint: .pink, title: s("Ayu.Pro.VoiceChanger.Enable"), subtitle: s("Ayu.Pro.VoiceChanger.Info"), value: pro.voiceChangerEnabled, enabled: true))
    entries.append(.link(id: 420, section: .voiceChanger, link: .voiceChangerSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.VoiceChanger.Settings"), label: pro.voiceChangerPreset.capitalized))
    entries.append(.footer(id: 430, section: .voiceChanger, text: s("Ayu.Pro.VoiceChanger.Footer")))

    // Gravity UI
    entries.append(.header(id: 500, section: .gravityUI, text: s("Ayu.Pro.GravityUI")))
    entries.append(.toggle(id: 510, section: .gravityUI, key: .gravityUI, symbol: "circle.grid.3x3.fill", tint: .orange, title: s("Ayu.Pro.GravityUI.Enable"), subtitle: s("Ayu.Pro.GravityUI.Info"), value: pro.gravityUIEnabled, enabled: true))
    entries.append(.link(id: 520, section: .gravityUI, link: .gravityUISettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.GravityUI.Settings"), label: ""))
    entries.append(.footer(id: 530, section: .gravityUI, text: s("Ayu.Pro.GravityUI.Footer")))

    // Duck Mode
    entries.append(.header(id: 600, section: .duckMode, text: s("Ayu.Pro.DuckMode")))
    entries.append(.toggle(id: 610, section: .duckMode, key: .duckMode, symbol: "duck.fill", tint: .orange, title: s("Ayu.Pro.DuckMode.Enable"), subtitle: s("Ayu.Pro.DuckMode.Info"), value: pro.duckModeEnabled, enabled: true))
    entries.append(.link(id: 620, section: .duckMode, link: .duckModeSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.DuckMode.Settings"), label: pro.duckModeTrigger.capitalized))
    entries.append(.footer(id: 630, section: .duckMode, text: s("Ayu.Pro.DuckMode.Footer")))

    // Anti-Delete
    entries.append(.header(id: 700, section: .antiDelete, text: s("Ayu.Pro.AntiDelete")))
    entries.append(.toggle(id: 710, section: .antiDelete, key: .antiDelete, symbol: "trash.slash.fill", tint: .red, title: s("Ayu.Pro.AntiDelete.Enable"), subtitle: s("Ayu.Pro.AntiDelete.Info"), value: pro.antiDeleteEnabled, enabled: true))
    entries.append(.toggle(id: 715, section: .antiDelete, key: .antiEdit, symbol: "pencil.slash.fill", tint: .orange, title: s("Ayu.Pro.AntiEdit.Enable"), subtitle: s("Ayu.Pro.AntiEdit.Info"), value: pro.antiEditEnabled, enabled: true))
    entries.append(.link(id: 720, section: .antiDelete, link: .antiDeleteSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.AntiDelete.Settings"), label: ""))
    entries.append(.footer(id: 730, section: .antiDelete, text: s("Ayu.Pro.AntiDelete.Footer")))

    // Chat Lock
    entries.append(.header(id: 800, section: .chatLock, text: s("Ayu.Pro.ChatLock")))
    entries.append(.toggle(id: 810, section: .chatLock, key: .chatLock, symbol: "lock.fill", tint: .green, title: s("Ayu.Pro.ChatLock.Enable"), subtitle: s("Ayu.Pro.ChatLock.Info"), value: pro.chatLockEnabled, enabled: true))
    entries.append(.link(id: 820, section: .chatLock, link: .chatLockSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.ChatLock.Settings"), label: "\(pro.chatLockedChats.count)"))
    entries.append(.footer(id: 830, section: .chatLock, text: s("Ayu.Pro.ChatLock.Footer")))

    // Scheduler
    entries.append(.header(id: 900, section: .scheduler, text: s("Ayu.Pro.Scheduler")))
    entries.append(.toggle(id: 910, section: .scheduler, key: .scheduler, symbol: "calendar.badge.clock", tint: .blue, title: s("Ayu.Pro.Scheduler.Enable"), subtitle: s("Ayu.Pro.Scheduler.Info"), value: pro.schedulerEnabled, enabled: true))
    entries.append(.link(id: 920, section: .scheduler, link: .schedulerSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Scheduler.Settings"), label: ""))
    entries.append(.footer(id: 930, section: .scheduler, text: s("Ayu.Pro.Scheduler.Footer")))

    // Themes
    entries.append(.header(id: 1000, section: .themes, text: s("Ayu.Pro.Themes")))
    entries.append(.toggle(id: 1010, section: .themes, key: .customTheme, symbol: "paintbrush.fill", tint: .pink, title: s("Ayu.Pro.Themes.Enable"), subtitle: s("Ayu.Pro.Themes.Info"), value: pro.customThemeEnabled, enabled: true))
    entries.append(.link(id: 1020, section: .themes, link: .themeDesigner, symbol: "paintpalette.fill", tint: .purple, title: s("Ayu.Pro.Themes.Designer"), label: "\(pro.customThemes.count)"))
    entries.append(.footer(id: 1030, section: .themes, text: s("Ayu.Pro.Themes.Footer")))

    // Advanced Folders
    entries.append(.header(id: 1100, section: .folders, text: s("Ayu.Pro.Folders")))
    entries.append(.toggle(id: 1110, section: .folders, key: .advancedFolders, symbol: "folder.fill.badge.gearshape", tint: .indigo, title: s("Ayu.Pro.Folders.Enable"), subtitle: s("Ayu.Pro.Folders.Info"), value: pro.advancedFoldersEnabled, enabled: true))
    entries.append(.link(id: 1120, section: .folders, link: .folderDesigner, symbol: "folder.badge.plus", tint: .blue, title: s("Ayu.Pro.Folders.Designer"), label: "\(pro.advancedFoldersSmartRules.count)"))
    entries.append(.footer(id: 1130, section: .folders, text: s("Ayu.Pro.Folders.Footer")))

    // User Scripts
    entries.append(.header(id: 1200, section: .scripts, text: s("Ayu.Pro.Scripts")))
    entries.append(.toggle(id: 1210, section: .scripts, key: .userScripts, symbol: "curlybraces", tint: .teal, title: s("Ayu.Pro.Scripts.Enable"), subtitle: s("Ayu.Pro.Scripts.Info"), value: pro.userScriptsEnabled, enabled: true))
    entries.append(.link(id: 1220, section: .scripts, link: .scriptManager, symbol: "doc.text.fill", tint: .blue, title: s("Ayu.Pro.Scripts.Manager"), label: "\(pro.userScriptsCustomScripts.count)"))
    entries.append(.footer(id: 1230, section: .scripts, text: s("Ayu.Pro.Scripts.Footer")))

    // AyuSync
    entries.append(.header(id: 1300, section: .ayuSync, text: s("Ayu.Pro.AyuSync")))
    entries.append(.toggle(id: 1310, section: .ayuSync, key: .ayuSync, symbol: "arrow.triangle.2.circlepath.icloud.fill", tint: .blue, title: s("Ayu.Pro.AyuSync.Enable"), subtitle: s("Ayu.Pro.AyuSync.Info"), value: pro.ayuSyncEnabled, enabled: true))
    entries.append(.link(id: 1320, section: .ayuSync, link: .ayuSyncSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.AyuSync.Settings"), label: pro.ayuSyncProvider.capitalized))
    entries.append(.footer(id: 1330, section: .ayuSync, text: s("Ayu.Pro.AyuSync.Footer")))

    // Passport
    entries.append(.header(id: 1400, section: .passport, text: s("Ayu.Pro.Passport")))
    entries.append(.toggle(id: 1410, section: .passport, key: .passport, symbol: "person.badge.key.fill", tint: .purple, title: s("Ayu.Pro.Passport.Enable"), subtitle: s("Ayu.Pro.Passport.Info"), value: pro.passportEnabled, enabled: true))
    entries.append(.link(id: 1420, section: .passport, link: .passportManager, symbol: "doc.fill", tint: .blue, title: s("Ayu.Pro.Passport.Manager"), label: "\(pro.passportDocuments.count)"))
    entries.append(.footer(id: 1430, section: .passport, text: s("Ayu.Pro.Passport.Footer")))

    // Advanced Privacy
    entries.append(.header(id: 1500, section: .privacy, text: s("Ayu.Pro.Privacy")))
    entries.append(.toggle(id: 1510, section: .privacy, key: .advancedPrivacy, symbol: "hand.raised.fill", tint: .gray, title: s("Ayu.Pro.Privacy.Enable"), subtitle: s("Ayu.Pro.Privacy.Info"), value: pro.advancedPrivacyEnabled, enabled: true))
    entries.append(.link(id: 1520, section: .privacy, link: .privacySettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Privacy.Settings"), label: ""))
    entries.append(.footer(id: 1530, section: .privacy, text: s("Ayu.Pro.Privacy.Footer")))

    // Media Tools
    entries.append(.header(id: 1600, section: .media, text: s("Ayu.Pro.Media")))
    entries.append(.toggle(id: 1610, section: .media, key: .mediaTools, symbol: "photo.fill.on.rectangle.fill", tint: .green, title: s("Ayu.Pro.Media.Enable"), subtitle: s("Ayu.Pro.Media.Info"), value: pro.mediaToolsEnabled, enabled: true))
    entries.append(.link(id: 1620, section: .media, link: .mediaToolsSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Media.Settings"), label: pro.mediaToolsDownloadQuality.capitalized))
    entries.append(.footer(id: 1630, section: .media, text: s("Ayu.Pro.Media.Footer")))

    // Notification Center
    entries.append(.header(id: 1700, section: .notifications, text: s("Ayu.Pro.Notifications")))
    entries.append(.toggle(id: 1710, section: .notifications, key: .notificationCenter, symbol: "bell.badge.fill", tint: .orange, title: s("Ayu.Pro.Notifications.Enable"), subtitle: s("Ayu.Pro.Notifications.Info"), value: pro.notificationCenterEnabled, enabled: true))
    entries.append(.link(id: 1720, section: .notifications, link: .notificationSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Notifications.Settings"), label: "\(pro.notificationCenterFilters.count)"))
    entries.append(.footer(id: 1730, section: .notifications, text: s("Ayu.Pro.Notifications.Footer")))

    // Chat Enhancements
    entries.append(.header(id: 1800, section: .chatEnhancements, text: s("Ayu.Pro.ChatEnhancements")))
    entries.append(.toggle(id: 1810, section: .chatEnhancements, key: .chatEnhancements, symbol: "bubble.left.and.bubble.right.fill", tint: .blue, title: s("Ayu.Pro.ChatEnhancements.Enable"), subtitle: s("Ayu.Pro.ChatEnhancements.Info"), value: pro.chatEnhancementsEnabled, enabled: true))
    entries.append(.link(id: 1820, section: .chatEnhancements, link: .chatEnhancementSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.ChatEnhancements.Settings"), label: ""))
    entries.append(.footer(id: 1830, section: .chatEnhancements, text: s("Ayu.Pro.ChatEnhancements.Footer")))

    // Performance
    entries.append(.header(id: 1900, section: .performance, text: s("Ayu.Pro.Performance")))
    entries.append(.toggle(id: 1910, section: .performance, key: .performanceMode, symbol: "speedometer", tint: .green, title: s("Ayu.Pro.Performance.Enable"), subtitle: s("Ayu.Pro.Performance.Info"), value: pro.performanceMode != "balanced", enabled: true))
    entries.append(.link(id: 1920, section: .performance, link: .performanceSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Performance.Settings"), label: pro.performanceMode.capitalized))
    entries.append(.footer(id: 1930, section: .performance, text: s("Ayu.Pro.Performance.Footer")))

    // Developer
    entries.append(.header(id: 2000, section: .developer, text: s("Ayu.Pro.Developer")))
    entries.append(.toggle(id: 2010, section: .developer, key: .developerMode, symbol: "hammer.fill", tint: .gray, title: s("Ayu.Pro.Developer.Enable"), subtitle: s("Ayu.Pro.Developer.Info"), value: pro.developerMode, enabled: true))
    entries.append(.link(id: 2020, section: .developer, link: .developerSettings, symbol: "gear", tint: .blue, title: s("Ayu.Pro.Developer.Settings"), label: ""))
    entries.append(.footer(id: 2030, section: .developer, text: s("Ayu.Pro.Developer.Footer")))

    return entries
}

private func ayuProApplyToggle(context: AccountContext, key: AyuProToggle, value: Bool, present: @escaping (ViewController) -> Void) {
    let settings = AyuGramSettings.shared
    switch key {
    case .doubleBottom: settings.updateProFeatures { $0.doubleBottomEnabled = value }
    case .spyMode: settings.updateProFeatures { $0.spyModeEnabled = value }
    case .autoTranslate: settings.updateProFeatures { $0.autoTranslateEnabled = value }
    case .voiceChanger: settings.updateProFeatures { $0.voiceChangerEnabled = value }
    case .gravityUI: settings.updateProFeatures { $0.gravityUIEnabled = value }
    case .duckMode: settings.updateProFeatures { $0.duckModeEnabled = value }
    case .antiDelete: settings.updateProFeatures { $0.antiDeleteEnabled = value }
    case .antiEdit: settings.updateProFeatures { $0.antiEditEnabled = value }
    case .chatLock: settings.updateProFeatures { $0.chatLockEnabled = value }
    case .scheduler: settings.updateProFeatures { $0.schedulerEnabled = value }
    case .customTheme: settings.updateProFeatures { $0.customThemeEnabled = value }
    case .advancedFolders: settings.updateProFeatures { $0.advancedFoldersEnabled = value }
    case .userScripts: settings.updateProFeatures { $0.userScriptsEnabled = value }
    case .ayuSync: settings.updateProFeatures { $0.ayuSyncEnabled = value }
    case .passport: settings.updateProFeatures { $0.passportEnabled = value }
    case .advancedPrivacy: settings.updateProFeatures { $0.advancedPrivacyEnabled = value }
    case .mediaTools: settings.updateProFeatures { $0.mediaToolsEnabled = value }
    case .notificationCenter: settings.updateProFeatures { $0.notificationCenterEnabled = value }
    case .chatEnhancements: settings.updateProFeatures { $0.chatEnhancementsEnabled = value }
    case .performanceMode:
        settings.updateProFeatures { $0.performanceMode = value ? "performance" : "balanced" }
    case .developerMode: settings.updateProFeatures { $0.developerMode = value }
    }
}

private func ayuProOpenLink(context: AccountContext, link: AyuProLink, push: @escaping (ViewController) -> Void, present: @escaping (ViewController) -> Void) {
    switch link {
    case .doubleBottomSettings:
        push(ayuGramDoubleBottomController(context: context))
    case .spyModeSettings:
        push(ayuGramSpyModeController(context: context))
    case .translateSettings:
        push(ayuGramTranslateController(context: context))
    case .voiceChangerSettings:
        push(ayuGramVoiceChangerController(context: context))
    case .gravityUISettings:
        push(ayuGramGravityUIController(context: context))
    case .duckModeSettings:
        push(ayuGramDuckModeController(context: context))
    case .antiDeleteSettings:
        push(ayuGramAntiDeleteController(context: context))
    case .chatLockSettings:
        push(ayuGramChatLockController(context: context))
    case .schedulerSettings:
        push(ayuGramSchedulerController(context: context))
    case .themeDesigner:
        push(ayuGramThemeDesignerController(context: context))
    case .folderDesigner:
        push(ayuGramFolderDesignerController(context: context))
    case .scriptManager:
        push(ayuGramScriptManagerController(context: context))
    case .ayuSyncSettings:
        push(ayuGramAyuSyncController(context: context))
    case .passportManager:
        push(ayuGramPassportController(context: context))
    case .privacySettings:
        push(ayuGramAdvancedPrivacyController(context: context))
    case .mediaToolsSettings:
        push(ayuGramMediaToolsController(context: context))
    case .notificationSettings:
        push(ayuGramNotificationCenterController(context: context))
    case .chatEnhancementSettings:
        push(ayuGramChatEnhancementController(context: context))
    case .performanceSettings:
        push(ayuGramPerformanceController(context: context))
    case .developerSettings:
        push(ayuGramDeveloperController(context: context))
    case let .page(page):
        push(ayuGramProFeaturesScreen(context: context, page: page))
    }
}

public func ayuGramProFeaturesScreen(context: AccountContext) -> ViewController {
    return ayuGramProFeaturesScreen(context: context, page: .main)
}

private func ayuGramProFeaturesScreen(context: AccountContext, page: AyuProPage) -> ViewController {
    var pushController: ((ViewController) -> Void)?
    var presentController: ((ViewController) -> Void)?
    let changes = Signal<Int, NoError> { subscriber in
        subscriber.putNext(0)
        let observer = NotificationCenter.default.addObserver(forName: AyuGramSettings.didChange, object: nil, queue: .main) { _ in
            subscriber.putNext(0)
        }
        return ActionDisposable {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    let arguments = AyuProArguments(toggle: { key, value in
        ayuProApplyToggle(context: context, key: key, value: value, present: { presentController?($0) })
    }, open: { link in
        ayuProOpenLink(context: context, link: link, push: { pushController?($0) }, present: { presentController?($0) })
    })
    let signal = combineLatest(context.sharedContext.presentationData, changes)
    |> deliverOnMainQueue
    |> map { data, _ -> (ItemListControllerState, (ItemListNodeState, AyuProArguments)) in
        let pro = AyuGramSettings.shared.proFeatures
        let entries = ayuProEntries(page: page, data: data, pro: pro)
        let state = ItemListControllerState(presentationData: ItemListPresentationData(data), title: .text(page == .main ? "" : i18n(page.titleKey, data.strings.baseLanguageCode)), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: data.strings.Common_Back))
        let listState = ItemListNodeState(presentationData: ItemListPresentationData(data), entries: entries, style: .blocks, animateChanges: true)
        return (state, (listState, arguments))
    }
    let controller = ItemListController(context: context, state: signal)
    pushController = { [weak controller] next in
        (controller?.navigationController as? NavigationController)?.pushViewController(next)
    }
    presentController = { [weak controller] next in
        controller?.present(next, in: .window(.root))
    }
    return controller
}

// MARK: - Real settings controllers for each feature

final class AyuProSettingsArguments {
    let toggle: (String, Bool) -> Void
    let value: (String) -> Bool
    init(toggle: @escaping (String, Bool) -> Void, value: @escaping (String) -> Bool) {
        self.toggle = toggle
        self.value = value
    }
}

enum AyuProSimpleEntry: ItemListNodeEntry {
    case header(id: Int, text: String)
    case toggle(id: Int, key: String, symbol: String, tint: AyuScreenTint, title: String, value: Bool)
    case footer(id: Int, text: String)

    var section: ItemListSectionId { return 0 }

    var stableId: Int {
        switch self {
        case let .header(id, _), let .footer(id, _):
            return id
        case let .toggle(id, _, _, _, _, _):
            return id
        }
    }

    static func ==(lhs: AyuProSimpleEntry, rhs: AyuProSimpleEntry) -> Bool {
        switch (lhs, rhs) {
        case let (.header(lid, ltext), .header(rid, rtext)), let (.footer(lid, ltext), .footer(rid, rtext)):
            return lid == rid && ltext == rtext
        case let (.toggle(lid, lkey, lsymbol, ltint, ltitle, lvalue), .toggle(rid, rkey, rsymbol, rtint, rtitle, rvalue)):
            return lid == rid && lkey == rkey && lsymbol == rsymbol && ltint == rtint && ltitle == rtitle && lvalue == rvalue
        default:
            return false
        }
    }

    static func <(lhs: AyuProSimpleEntry, rhs: AyuProSimpleEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! AyuProSettingsArguments
        switch self {
        case let .header(_, text):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: text, sectionId: 0)
        case let .toggle(_, key, symbol, tint, title, value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, icon: ayuGramRowIcon(symbol, color: tint.color), title: title, text: nil, value: value, enabled: true, maximumNumberOfLines: 0, sectionId: 0, style: .blocks, updated: { value in
                arguments.toggle(key, value)
            })
        case let .footer(_, text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: 0)
        }
    }
}

func ayuProSimpleSettingsController(
    context: AccountContext,
    titleKey: String,
    rows: [(key: String, titleKey: String, symbol: String, tint: AyuScreenTint)],
    footerKey: String?
) -> ViewController {
    var presentController: ((ViewController) -> Void)?
    let changes = Signal<Int, NoError> { subscriber in
        subscriber.putNext(0)
        let observer = NotificationCenter.default.addObserver(forName: AyuGramSettings.didChange, object: nil, queue: .main) { _ in
            subscriber.putNext(0)
        }
        return ActionDisposable {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    let arguments = AyuProSettingsArguments(toggle: { key, value in
        AyuGramSettings.shared.updateProFeatures { flags in
            ayuProSetBoolFlag(flags: &flags, key: key, value: value)
        }
    }, value: { key in
        AyuGramSettings.shared.proFeatures.boolFlag(key: key)
    })
    let signal = combineLatest(context.sharedContext.presentationData, changes)
    |> deliverOnMainQueue
    |> map { data, _ -> (ItemListControllerState, (ItemListNodeState, AyuProSettingsArguments)) in
        let locale = data.strings.baseLanguageCode
        func s(_ key: String) -> String { return i18n(key, locale) }
        var entries: [AyuProSimpleEntry] = []
        entries.append(.header(id: 10, text: s(titleKey)))
        for (index, row) in rows.enumerated() {
            let enabled = arguments.value(row.key)
            entries.append(.toggle(id: 20 + index, key: row.key, symbol: row.symbol, tint: row.tint, title: s(row.titleKey), value: enabled))
        }
        if let footerKey = footerKey {
            entries.append(.footer(id: 900, text: s(footerKey)))
        }
        let state = ItemListControllerState(presentationData: ItemListPresentationData(data), title: .text(s(titleKey)), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: data.strings.Common_Back))
        let listState = ItemListNodeState(presentationData: ItemListPresentationData(data), entries: entries, style: .blocks, animateChanges: true)
        return (state, (listState, arguments))
    }
    let controller = ItemListController(context: context, state: signal)
    presentController = { [weak controller] next in
        controller?.present(next, in: .window(.root))
    }
    return controller
}

// Helper: read/write a bool flag by string key on AyuGramProFeatureFlags
extension AyuGramProFeatureFlags {
    func boolFlag(key: String) -> Bool {
        switch key {
        case "doubleBottomBiometry": return doubleBottomBiometry
        case "spyModeHideOnline": return spyModeHideOnline
        case "spyModeHideTyping": return spyModeHideTyping
        case "spyModeHideRead": return spyModeHideRead
        case "spyModeHideRecording": return spyModeHideRecording
        case "spyModeHideScreenshot": return spyModeHideScreenshot
        case "spyModeAutoRead": return spyModeAutoRead
        case "spyModeStealthMedia": return spyModeStealthMedia
        case "autoTranslateIncomingOnly": return autoTranslateIncomingOnly
        case "autoTranslateShowOriginal": return autoTranslateShowOriginal
        case "voiceChangerApplyToVoiceMessages": return voiceChangerApplyToVoiceMessages
        case "voiceChangerApplyToCalls": return voiceChangerApplyToCalls
        case "gravityUIAnimations": return gravityUIAnimations
        case "gravityUIParallax": return gravityUIParallax
        case "gravityUIReduceMotion": return gravityUIReduceMotion
        case "duckModeAutoLock": return duckModeAutoLock
        case "duckModeShowFakeContent": return duckModeShowFakeContent
        case "duckModeHideNotifications": return duckModeHideNotifications
        case "antiDeleteShowDeleted": return antiDeleteShowDeleted
        case "antiDeleteNotify": return antiDeleteNotify
        case "antiDeleteSaveMedia": return antiDeleteSaveMedia
        case "antiEditShowOriginal": return antiEditShowOriginal
        case "antiEditNotify": return antiEditNotify
        case "chatLockBiometry": return chatLockBiometry
        case "chatLockHiddenFromRecents": return chatLockHiddenFromRecents
        case "chatLockHiddenFromSearch": return chatLockHiddenFromSearch
        case "chatLockShowInHiddenSection": return chatLockShowInHiddenSection
        case "schedulerShowInMenu": return schedulerShowInMenu
        case "schedulerRecurring": return schedulerRecurring
        case "customThemeAutoSwitch": return customThemeAutoSwitch
        case "advancedFoldersNested": return advancedFoldersNested
        case "advancedFoldersAutoSort": return advancedFoldersAutoSort
        case "advancedFoldersShowCounts": return advancedFoldersShowCounts
        case "userScriptsAutoRun": return userScriptsAutoRun
        case "userScriptsSandboxed": return userScriptsSandboxed
        case "userScriptsAllowNetwork": return userScriptsAllowNetwork
        case "userScriptsAllowStorage": return userScriptsAllowStorage
        case "userScriptsMarketplaceEnabled": return userScriptsMarketplaceEnabled
        case "ayuSyncEndToEndEncryption": return ayuSyncEndToEndEncryption
        case "ayuSyncAutoSync": return ayuSyncAutoSync
        case "passportEncryptedStorage": return passportEncryptedStorage
        case "passportAutoFill": return passportAutoFill
        case "passportShowInMenu": return passportShowInMenu
        case "advancedPrivacyAntiFingerprint": return advancedPrivacyAntiFingerprint
        case "advancedPrivacyRandomizeTiming": return advancedPrivacyRandomizeTiming
        case "advancedPrivacyFakeBattery": return advancedPrivacyFakeBattery
        case "advancedPrivacyFakeLocation": return advancedPrivacyFakeLocation
        case "advancedPrivacyBlockTrackers": return advancedPrivacyBlockTrackers
        case "advancedPrivacyClearCacheOnExit": return advancedPrivacyClearCacheOnExit
        case "advancedPrivacySecureKeyboard": return advancedPrivacySecureKeyboard
        case "mediaToolsAutoSave": return mediaToolsAutoSave
        case "mediaToolsCompressImages": return mediaToolsCompressImages
        case "mediaToolsConvertHeic": return mediaToolsConvertHeic
        case "mediaToolsRemoveMetadata": return mediaToolsRemoveMetadata
        case "mediaToolsBatchDownload": return mediaToolsBatchDownload
        case "notificationCenterGroupByChat": return notificationCenterGroupByChat
        case "notificationCenterShowPreview": return notificationCenterShowPreview
        case "notificationCenterQuickReply": return notificationCenterQuickReply
        case "notificationCenterMarkRead": return notificationCenterMarkRead
        case "notificationCenterBadgeCount": return notificationCenterBadgeCount
        case "chatEnhancementsPinToTop": return chatEnhancementsPinToTop
        case "chatEnhancementsSwipeActions": return chatEnhancementsSwipeActions
        case "chatEnhancementsLongPressMenu": return chatEnhancementsLongPressMenu
        case "chatEnhancementsBubbleStyles": return chatEnhancementsBubbleStyles
        case "chatEnhancementsMessageTranslation": return chatEnhancementsMessageTranslation
        case "chatEnhancementsLinkPreview": return chatEnhancementsLinkPreview
        case "chatEnhancementsRichFormatting": return chatEnhancementsRichFormatting
        case "chatEnhancementsCodeBlocks": return chatEnhancementsCodeBlocks
        case "chatEnhancementsMathRendering": return chatEnhancementsMathRendering
        case "chatEnhancementsMessageThreading": return chatEnhancementsMessageThreading
        case "performanceLimitFPS": return performanceLimitFPS
        case "performanceReduceAnimations": return performanceReduceAnimations
        case "performanceLowDataMode": return performanceLowDataMode
        case "performancePreloadMedia": return performancePreloadMedia
        case "performanceBackgroundRefresh": return performanceBackgroundRefresh
        case "developerShowDebugMenu": return developerShowDebugMenu
        case "developerNetworkInspector": return developerNetworkInspector
        case "developerUIInspector": return developerUIInspector
        case "developerPerformanceMonitor": return developerPerformanceMonitor
        case "developerCrashReporter": return developerCrashReporter
        default: return false
        }
    }
}

func ayuProSetBoolFlag(flags: inout AyuGramProFeatureFlags, key: String, value: Bool) {
    switch key {
    case "doubleBottomBiometry": flags.doubleBottomBiometry = value
    case "spyModeHideOnline": flags.spyModeHideOnline = value
    case "spyModeHideTyping": flags.spyModeHideTyping = value
    case "spyModeHideRead": flags.spyModeHideRead = value
    case "spyModeHideRecording": flags.spyModeHideRecording = value
    case "spyModeHideScreenshot": flags.spyModeHideScreenshot = value
    case "spyModeAutoRead": flags.spyModeAutoRead = value
    case "spyModeStealthMedia": flags.spyModeStealthMedia = value
    case "autoTranslateIncomingOnly": flags.autoTranslateIncomingOnly = value
    case "autoTranslateShowOriginal": flags.autoTranslateShowOriginal = value
    case "voiceChangerApplyToVoiceMessages": flags.voiceChangerApplyToVoiceMessages = value
    case "voiceChangerApplyToCalls": flags.voiceChangerApplyToCalls = value
    case "gravityUIAnimations": flags.gravityUIAnimations = value
    case "gravityUIParallax": flags.gravityUIParallax = value
    case "gravityUIReduceMotion": flags.gravityUIReduceMotion = value
    case "duckModeAutoLock": flags.duckModeAutoLock = value
    case "duckModeShowFakeContent": flags.duckModeShowFakeContent = value
    case "duckModeHideNotifications": flags.duckModeHideNotifications = value
    case "antiDeleteShowDeleted": flags.antiDeleteShowDeleted = value
    case "antiDeleteNotify": flags.antiDeleteNotify = value
    case "antiDeleteSaveMedia": flags.antiDeleteSaveMedia = value
    case "antiEditShowOriginal": flags.antiEditShowOriginal = value
    case "antiEditNotify": flags.antiEditNotify = value
    case "chatLockBiometry": flags.chatLockBiometry = value
    case "chatLockHiddenFromRecents": flags.chatLockHiddenFromRecents = value
    case "chatLockHiddenFromSearch": flags.chatLockHiddenFromSearch = value
    case "chatLockShowInHiddenSection": flags.chatLockShowInHiddenSection = value
    case "schedulerShowInMenu": flags.schedulerShowInMenu = value
    case "schedulerRecurring": flags.schedulerRecurring = value
    case "customThemeAutoSwitch": flags.customThemeAutoSwitch = value
    case "advancedFoldersNested": flags.advancedFoldersNested = value
    case "advancedFoldersAutoSort": flags.advancedFoldersAutoSort = value
    case "advancedFoldersShowCounts": flags.advancedFoldersShowCounts = value
    case "userScriptsAutoRun": flags.userScriptsAutoRun = value
    case "userScriptsSandboxed": flags.userScriptsSandboxed = value
    case "userScriptsAllowNetwork": flags.userScriptsAllowNetwork = value
    case "userScriptsAllowStorage": flags.userScriptsAllowStorage = value
    case "userScriptsMarketplaceEnabled": flags.userScriptsMarketplaceEnabled = value
    case "ayuSyncEndToEndEncryption": flags.ayuSyncEndToEndEncryption = value
    case "ayuSyncAutoSync": flags.ayuSyncAutoSync = value
    case "passportEncryptedStorage": flags.passportEncryptedStorage = value
    case "passportAutoFill": flags.passportAutoFill = value
    case "passportShowInMenu": flags.passportShowInMenu = value
    case "advancedPrivacyAntiFingerprint": flags.advancedPrivacyAntiFingerprint = value
    case "advancedPrivacyRandomizeTiming": flags.advancedPrivacyRandomizeTiming = value
    case "advancedPrivacyFakeBattery": flags.advancedPrivacyFakeBattery = value
    case "advancedPrivacyFakeLocation": flags.advancedPrivacyFakeLocation = value
    case "advancedPrivacyBlockTrackers": flags.advancedPrivacyBlockTrackers = value
    case "advancedPrivacyClearCacheOnExit": flags.advancedPrivacyClearCacheOnExit = value
    case "advancedPrivacySecureKeyboard": flags.advancedPrivacySecureKeyboard = value
    case "mediaToolsAutoSave": flags.mediaToolsAutoSave = value
    case "mediaToolsCompressImages": flags.mediaToolsCompressImages = value
    case "mediaToolsConvertHeic": flags.mediaToolsConvertHeic = value
    case "mediaToolsRemoveMetadata": flags.mediaToolsRemoveMetadata = value
    case "mediaToolsBatchDownload": flags.mediaToolsBatchDownload = value
    case "notificationCenterGroupByChat": flags.notificationCenterGroupByChat = value
    case "notificationCenterShowPreview": flags.notificationCenterShowPreview = value
    case "notificationCenterQuickReply": flags.notificationCenterQuickReply = value
    case "notificationCenterMarkRead": flags.notificationCenterMarkRead = value
    case "notificationCenterBadgeCount": flags.notificationCenterBadgeCount = value
    case "chatEnhancementsPinToTop": flags.chatEnhancementsPinToTop = value
    case "chatEnhancementsSwipeActions": flags.chatEnhancementsSwipeActions = value
    case "chatEnhancementsLongPressMenu": flags.chatEnhancementsLongPressMenu = value
    case "chatEnhancementsBubbleStyles": flags.chatEnhancementsBubbleStyles = value
    case "chatEnhancementsMessageTranslation": flags.chatEnhancementsMessageTranslation = value
    case "chatEnhancementsLinkPreview": flags.chatEnhancementsLinkPreview = value
    case "chatEnhancementsRichFormatting": flags.chatEnhancementsRichFormatting = value
    case "chatEnhancementsCodeBlocks": flags.chatEnhancementsCodeBlocks = value
    case "chatEnhancementsMathRendering": flags.chatEnhancementsMathRendering = value
    case "chatEnhancementsMessageThreading": flags.chatEnhancementsMessageThreading = value
    case "performanceLimitFPS": flags.performanceLimitFPS = value
    case "performanceReduceAnimations": flags.performanceReduceAnimations = value
    case "performanceLowDataMode": flags.performanceLowDataMode = value
    case "performancePreloadMedia": flags.performancePreloadMedia = value
    case "performanceBackgroundRefresh": flags.performanceBackgroundRefresh = value
    case "developerShowDebugMenu": flags.developerShowDebugMenu = value
    case "developerNetworkInspector": flags.developerNetworkInspector = value
    case "developerUIInspector": flags.developerUIInspector = value
    case "developerPerformanceMonitor": flags.developerPerformanceMonitor = value
    case "developerCrashReporter": flags.developerCrashReporter = value
    default: break
    }
}

// MARK: - Individual feature settings controllers

private func ayuGramDoubleBottomController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.DoubleBottom.Settings",
        rows: [
            (key: "doubleBottomBiometry", titleKey: "Ayu.Pro.DoubleBottom.Biometry", symbol: "faceid", tint: .purple),
        ],
        footerKey: "Ayu.Pro.DoubleBottom.Footer"
    )
}

private func ayuGramSpyModeController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.SpyMode.Settings",
        rows: [
            (key: "spyModeHideOnline", titleKey: "Ayu.Pro.SpyMode.HideOnline", symbol: "wifi.slash", tint: .indigo),
            (key: "spyModeHideTyping", titleKey: "Ayu.Pro.SpyMode.HideTyping", symbol: "keyboard.fill", tint: .indigo),
            (key: "spyModeHideRead", titleKey: "Ayu.Pro.SpyMode.HideRead", symbol: "checkmark.seal.fill", tint: .indigo),
            (key: "spyModeHideRecording", titleKey: "Ayu.Pro.SpyMode.HideRecording", symbol: "mic.fill", tint: .indigo),
            (key: "spyModeHideScreenshot", titleKey: "Ayu.Pro.SpyMode.HideScreenshot", symbol: "camera.fill", tint: .indigo),
            (key: "spyModeAutoRead", titleKey: "Ayu.Pro.SpyMode.AutoRead", symbol: "arrow.down.circle.fill", tint: .indigo),
            (key: "spyModeStealthMedia", titleKey: "Ayu.Pro.SpyMode.StealthMedia", symbol: "photo.fill.on.rectangle.fill", tint: .indigo),
        ],
        footerKey: "Ayu.Pro.SpyMode.Footer"
    )
}

private func ayuGramTranslateController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Translate.Settings",
        rows: [
            (key: "autoTranslateIncomingOnly", titleKey: "Ayu.Pro.Translate.IncomingOnly", symbol: "arrow.down.bubble.fill", tint: .teal),
            (key: "autoTranslateShowOriginal", titleKey: "Ayu.Pro.Translate.ShowOriginal", symbol: "text.bubble.fill", tint: .teal),
        ],
        footerKey: "Ayu.Pro.Translate.Footer"
    )
}

private func ayuGramVoiceChangerController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.VoiceChanger.Settings",
        rows: [
            (key: "voiceChangerApplyToVoiceMessages", titleKey: "Ayu.Pro.VoiceChanger.ApplyToVoiceMessages", symbol: "mic.fill", tint: .pink),
            (key: "voiceChangerApplyToCalls", titleKey: "Ayu.Pro.VoiceChanger.ApplyToCalls", symbol: "phone.fill", tint: .pink),
        ],
        footerKey: "Ayu.Pro.VoiceChanger.Footer"
    )
}

private func ayuGramGravityUIController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.GravityUI.Settings",
        rows: [
            (key: "gravityUIAnimations", titleKey: "Ayu.Pro.GravityUI.Animations", symbol: "circle.grid.3x3.fill", tint: .orange),
            (key: "gravityUIParallax", titleKey: "Ayu.Pro.GravityUI.Parallax", symbol: "square.3.layers.3d.fill", tint: .orange),
            (key: "gravityUIReduceMotion", titleKey: "Ayu.Pro.GravityUI.ReduceMotion", symbol: "tortoise.fill", tint: .orange),
        ],
        footerKey: "Ayu.Pro.GravityUI.Footer"
    )
}

private func ayuGramDuckModeController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.DuckMode.Settings",
        rows: [
            (key: "duckModeAutoLock", titleKey: "Ayu.Pro.DuckMode.AutoLock", symbol: "lock.fill", tint: .orange),
            (key: "duckModeShowFakeContent", titleKey: "Ayu.Pro.DuckMode.ShowFakeContent", symbol: "duck.fill", tint: .orange),
            (key: "duckModeHideNotifications", titleKey: "Ayu.Pro.DuckMode.HideNotifications", symbol: "bell.slash.fill", tint: .orange),
        ],
        footerKey: "Ayu.Pro.DuckMode.Footer"
    )
}

private func ayuGramAntiDeleteController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.AntiDelete.Settings",
        rows: [
            (key: "antiDeleteShowDeleted", titleKey: "Ayu.Pro.AntiDelete.ShowDeleted", symbol: "trash.fill", tint: .red),
            (key: "antiDeleteNotify", titleKey: "Ayu.Pro.AntiDelete.Notify", symbol: "bell.fill", tint: .red),
            (key: "antiDeleteSaveMedia", titleKey: "Ayu.Pro.AntiDelete.SaveMedia", symbol: "arrow.down.to album", tint: .red),
            (key: "antiEditShowOriginal", titleKey: "Ayu.Pro.AntiEdit.ShowOriginal", symbol: "pencil.circle.fill", tint: .orange),
            (key: "antiEditNotify", titleKey: "Ayu.Pro.AntiEdit.Notify", symbol: "bell.badge.fill", tint: .orange),
        ],
        footerKey: "Ayu.Pro.AntiDelete.Footer"
    )
}

private func ayuGramChatLockController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.ChatLock.Settings",
        rows: [
            (key: "chatLockBiometry", titleKey: "Ayu.Pro.ChatLock.Biometry", symbol: "faceid", tint: .green),
            (key: "chatLockHiddenFromRecents", titleKey: "Ayu.Pro.ChatLock.HiddenFromRecents", symbol: "clock.badge.xmark", tint: .green),
            (key: "chatLockHiddenFromSearch", titleKey: "Ayu.Pro.ChatLock.HiddenFromSearch", symbol: "magnifyingglass.circle.fill", tint: .green),
            (key: "chatLockShowInHiddenSection", titleKey: "Ayu.Pro.ChatLock.ShowInHiddenSection", symbol: "folder.fill", tint: .green),
        ],
        footerKey: "Ayu.Pro.ChatLock.Footer"
    )
}

private func ayuGramSchedulerController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Scheduler.Settings",
        rows: [
            (key: "schedulerShowInMenu", titleKey: "Ayu.Pro.Scheduler.ShowInMenu", symbol: "list.bullet", tint: .blue),
            (key: "schedulerRecurring", titleKey: "Ayu.Pro.Scheduler.Recurring", symbol: "arrow.triangle.2.circlepath", tint: .blue),
        ],
        footerKey: "Ayu.Pro.Scheduler.Footer"
    )
}

private func ayuGramThemeDesignerController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Themes.Designer",
        rows: [
            (key: "customThemeAutoSwitch", titleKey: "Ayu.Pro.Themes.AutoSwitch", symbol: "paintpalette.fill", tint: .pink),
        ],
        footerKey: "Ayu.Pro.Themes.Footer"
    )
}

private func ayuGramFolderDesignerController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Folders.Designer",
        rows: [
            (key: "advancedFoldersNested", titleKey: "Ayu.Pro.Folders.Nested", symbol: "square.3.layers.3d.fill", tint: .indigo),
            (key: "advancedFoldersAutoSort", titleKey: "Ayu.Pro.Folders.AutoSort", symbol: "arrow.up.arrow.down", tint: .indigo),
            (key: "advancedFoldersShowCounts", titleKey: "Ayu.Pro.Folders.ShowCounts", symbol: "number.circle.fill", tint: .indigo),
        ],
        footerKey: "Ayu.Pro.Folders.Footer"
    )
}

private func ayuGramScriptManagerController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Scripts.Manager",
        rows: [
            (key: "userScriptsAutoRun", titleKey: "Ayu.Pro.Scripts.AutoRun", symbol: "play.fill", tint: .teal),
            (key: "userScriptsSandboxed", titleKey: "Ayu.Pro.Scripts.Sandboxed", symbol: "shield.fill", tint: .teal),
            (key: "userScriptsAllowNetwork", titleKey: "Ayu.Pro.Scripts.AllowNetwork", symbol: "network.fill", tint: .teal),
            (key: "userScriptsAllowStorage", titleKey: "Ayu.Pro.Scripts.AllowStorage", symbol: "externaldrive.fill", tint: .teal),
        ],
        footerKey: "Ayu.Pro.Scripts.Footer"
    )
}

private func ayuGramAyuSyncController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.AyuSync.Settings",
        rows: [
            (key: "ayuSyncEndToEndEncryption", titleKey: "Ayu.Pro.AyuSync.EndToEndEncryption", symbol: "lock.shield.fill", tint: .blue),
            (key: "ayuSyncAutoSync", titleKey: "Ayu.Pro.AyuSync.AutoSync", symbol: "arrow.triangle.2.circlepath.icloud.fill", tint: .blue),
        ],
        footerKey: "Ayu.Pro.AyuSync.Footer"
    )
}

private func ayuGramPassportController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Passport.Manager",
        rows: [
            (key: "passportEncryptedStorage", titleKey: "Ayu.Pro.Passport.EncryptedStorage", symbol: "lock.fill", tint: .purple),
            (key: "passportAutoFill", titleKey: "Ayu.Pro.Passport.AutoFill", symbol: "text.cursor", tint: .purple),
            (key: "passportShowInMenu", titleKey: "Ayu.Pro.Passport.ShowInMenu", symbol: "list.bullet.rectangle", tint: .purple),
        ],
        footerKey: "Ayu.Pro.Passport.Footer"
    )
}

private func ayuGramAdvancedPrivacyController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Privacy.Settings",
        rows: [
            (key: "advancedPrivacyAntiFingerprint", titleKey: "Ayu.Pro.AdvancedPrivacy.AntiFingerprint", symbol: "fingerprint", tint: .gray),
            (key: "advancedPrivacyRandomizeTiming", titleKey: "Ayu.Pro.AdvancedPrivacy.RandomizeTiming", symbol: "clock.fill", tint: .gray),
            (key: "advancedPrivacyFakeBattery", titleKey: "Ayu.Pro.AdvancedPrivacy.FakeBattery", symbol: "battery.100.fill", tint: .gray),
            (key: "advancedPrivacyFakeLocation", titleKey: "Ayu.Pro.AdvancedPrivacy.FakeLocation", symbol: "location.fill", tint: .gray),
            (key: "advancedPrivacyBlockTrackers", titleKey: "Ayu.Pro.AdvancedPrivacy.BlockTrackers", symbol: "hand.raised.fill", tint: .gray),
            (key: "advancedPrivacyClearCacheOnExit", titleKey: "Ayu.Pro.AdvancedPrivacy.ClearCacheOnExit", symbol: "trash.fill", tint: .gray),
            (key: "advancedPrivacySecureKeyboard", titleKey: "Ayu.Pro.AdvancedPrivacy.SecureKeyboard", symbol: "keyboard.fill", tint: .gray),
        ],
        footerKey: "Ayu.Pro.Privacy.Footer"
    )
}

private func ayuGramMediaToolsController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Media.Settings",
        rows: [
            (key: "mediaToolsAutoSave", titleKey: "Ayu.Pro.Media.AutoSave", symbol: "arrow.down.circle.fill", tint: .green),
            (key: "mediaToolsCompressImages", titleKey: "Ayu.Pro.Media.CompressImages", symbol: "compress.fill", tint: .green),
            (key: "mediaToolsConvertHeic", titleKey: "Ayu.Pro.Media.ConvertHeic", symbol: "photo.fill", tint: .green),
            (key: "mediaToolsRemoveMetadata", titleKey: "Ayu.Pro.Media.RemoveMetadata", symbol: "tag.fill", tint: .green),
            (key: "mediaToolsBatchDownload", titleKey: "Ayu.Pro.Media.BatchDownload", symbol: "square.stack.3dl.fill", tint: .green),
        ],
        footerKey: "Ayu.Pro.Media.Footer"
    )
}

private func ayuGramNotificationCenterController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Notifications.Settings",
        rows: [
            (key: "notificationCenterGroupByChat", titleKey: "Ayu.Pro.Notifications.GroupByChat", symbol: "bubble.left.and.bubble.right", tint: .orange),
            (key: "notificationCenterShowPreview", titleKey: "Ayu.Pro.Notifications.ShowPreview", symbol: "eye.fill", tint: .orange),
            (key: "notificationCenterQuickReply", titleKey: "Ayu.Pro.Notifications.QuickReply", symbol: "arrowshape.turn.up.right.fill", tint: .orange),
            (key: "notificationCenterMarkRead", titleKey: "Ayu.Pro.Notifications.MarkRead", symbol: "checkmark.circle.fill", tint: .orange),
            (key: "notificationCenterBadgeCount", titleKey: "Ayu.Pro.Notifications.BadgeCount", symbol: "number.circle.fill", tint: .orange),
        ],
        footerKey: "Ayu.Pro.Notifications.Footer"
    )
}

private func ayuGramChatEnhancementController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.ChatEnhancements.Settings",
        rows: [
            (key: "chatEnhancementsPinToTop", titleKey: "Ayu.Pro.ChatEnhancements.PinToTop", symbol: "pin.fill", tint: .blue),
            (key: "chatEnhancementsSwipeActions", titleKey: "Ayu.Pro.ChatEnhancements.SwipeActions", symbol: "arrow.backward", tint: .blue),
            (key: "chatEnhancementsLongPressMenu", titleKey: "Ayu.Pro.ChatEnhancements.LongPressMenu", symbol: "touch.fill", tint: .blue),
            (key: "chatEnhancementsBubbleStyles", titleKey: "Ayu.Pro.ChatEnhancements.BubbleStyles", symbol: "bubble.right.fill", tint: .blue),
            (key: "chatEnhancementsMessageTranslation", titleKey: "Ayu.Pro.ChatEnhancements.MessageTranslation", symbol: "translate", tint: .blue),
            (key: "chatEnhancementsLinkPreview", titleKey: "Ayu.Pro.ChatEnhancements.LinkPreview", symbol: "link.circle.fill", tint: .blue),
            (key: "chatEnhancementsRichFormatting", titleKey: "Ayu.Pro.ChatEnhancements.RichFormatting", symbol: "textformat", tint: .blue),
            (key: "chatEnhancementsCodeBlocks", titleKey: "Ayu.Pro.ChatEnhancements.CodeBlocks", symbol: "curlybraces", tint: .blue),
            (key: "chatEnhancementsMathRendering", titleKey: "Ayu.Pro.ChatEnhancements.MathRendering", symbol: "function", tint: .blue),
            (key: "chatEnhancementsMessageThreading", titleKey: "Ayu.Pro.ChatEnhancements.MessageThreading", symbol: "arrow.turn.up.left.fill", tint: .blue),
        ],
        footerKey: "Ayu.Pro.ChatEnhancements.Footer"
    )
}

private func ayuGramPerformanceController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Performance.Settings",
        rows: [
            (key: "performanceLimitFPS", titleKey: "Ayu.Pro.Performance.LimitFPS", symbol: "speedometer", tint: .green),
            (key: "performanceReduceAnimations", titleKey: "Ayu.Pro.Performance.ReduceAnimations", symbol: "tortoise.fill", tint: .green),
            (key: "performanceLowDataMode", titleKey: "Ayu.Pro.Performance.LowDataMode", symbol: "arrow.down.circle.dotted", tint: .green),
            (key: "performancePreloadMedia", titleKey: "Ayu.Pro.Performance.PreloadMedia", symbol: "arrow.down.circle.fill", tint: .green),
            (key: "performanceBackgroundRefresh", titleKey: "Ayu.Pro.Performance.BackgroundRefresh", symbol: "arrow.counterclockwise", tint: .green),
        ],
        footerKey: "Ayu.Pro.Performance.Footer"
    )
}

private func ayuGramDeveloperController(context: AccountContext) -> ViewController {
    return ayuProSimpleSettingsController(
        context: context,
        titleKey: "Ayu.Pro.Developer.Settings",
        rows: [
            (key: "developerShowDebugMenu", titleKey: "Ayu.Pro.Developer.ShowDebugMenu", symbol: "ladybug.fill", tint: .gray),
            (key: "developerNetworkInspector", titleKey: "Ayu.Pro.Developer.NetworkInspector", symbol: "network.fill", tint: .gray),
            (key: "developerUIInspector", titleKey: "Ayu.Pro.Developer.UIInspector", symbol: "eyedropper.full", tint: .gray),
            (key: "developerPerformanceMonitor", titleKey: "Ayu.Pro.Developer.PerformanceMonitor", symbol: "chart.bar.fill", tint: .gray),
            (key: "developerCrashReporter", titleKey: "Ayu.Pro.Developer.CrashReporter", symbol: "exclamationmark.triangle.fill", tint: .gray),
        ],
        footerKey: "Ayu.Pro.Developer.Footer"
    )
}