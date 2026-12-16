import Foundation
import SwiftSignalKit
import TelegramCore
import Postbox
import Display

// MARK: - AyuGram Pro Features (Jailbreak-style features for Telegram iOS)

public final class AyuGramProFeatures {
    public static let shared = AyuGramProFeatures()

    private let defaults: UserDefaults
    private let lock = NSLock()
    private let key = "swiftgram.ayuGram.pro.features.v1"
    private var cache: AyuGramProFeatureFlags?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var value: AyuGramProFeatureFlags {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.readValue()
    }

    private func readValue() -> AyuGramProFeatureFlags {
        if let cache = self.cache {
            return cache
        }
        let value = self.defaults.data(forKey: self.key).flatMap { try? JSONDecoder().decode(AyuGramProFeatureFlags.self, from: $0) } ?? AyuGramProFeatureFlags()
        self.cache = value
        return value
    }

    public func update(_ transform: (inout AyuGramProFeatureFlags) -> Void) {
        self.lock.lock()
        var value = self.readValue()
        transform(&value)
        if let data = try? JSONEncoder().encode(value) {
            self.defaults.set(data, forKey: self.key)
        }
        self.cache = value
        self.lock.unlock()
        NotificationCenter.default.post(name: AyuGramSettings.didChange, object: nil)
    }
}

public struct AyuGramProFeatureFlags: Codable, Equatable {
    // MARK: - Double Bottom / Hidden Features
    public var doubleBottomEnabled = false
    public var doubleBottomPassword = ""
    public var doubleBottomBiometry = false
    public var doubleBottomFakePasscode = ""
    public var doubleBottomHiddenChats: [Int64] = []
    public var doubleBottomHiddenFolders: [Int64] = []
    public var doubleBottomHiddenAccounts: [Int64] = []

    // MARK: - Spy Mode
    public var spyModeEnabled = false
    public var spyModeHideOnline = true
    public var spyModeHideTyping = true
    public var spyModeHideRead = true
    public var spyModeHideRecording = true
    public var spyModeHideScreenshot = true
    public var spyModeAutoRead = false
    public var spyModeStealthMedia = false

    // MARK: - Auto-Translate
    public var autoTranslateEnabled = false
    public var autoTranslateTargetLang = "en"
    public var autoTranslateProvider = "apple" // apple, google, deepl
    public var autoTranslateIncomingOnly = true
    public var autoTranslateShowOriginal = true
    public var autoTranslateApiKey = ""
    public var autoTranslateCustomEndpoint = ""

    // MARK: - Voice Changer
    public var voiceChangerEnabled = false
    public var voiceChangerPreset = "normal" // normal, robot, deep, helium, alien, custom
    public var voiceChangerPitch: Float = 1.0
    public var voiceChangerSpeed: Float = 1.0
    public var voiceChangerFormant: Float = 1.0
    public var voiceChangerReverb: Float = 0.0
    public var voiceChangerApplyToVoiceMessages = true
    public var voiceChangerApplyToCalls = false
    public var voiceChangerCustomPresets: [VoiceChangerPreset] = []

    // MARK: - Gravity UI
    public var gravityUIEnabled = false
    public var gravityUIStrength: Float = 0.5
    public var gravityUIAnimations = true
    public var gravityUIParallax = true
    public var gravityUISpringDamping: Float = 0.7
    public var gravityUIMass: Float = 1.0
    public var gravityUIReduceMotion = false

    // MARK: - Duck Mode
    public var duckModeEnabled = false
    public var duckModeTrigger = "shake" // shake, tripleTap, volumeDown, widget
    public var duckModeBlurIntensity: Float = 0.8
    public var duckModeShowFakeContent = true
    public var duckModeFakeChats: [DuckModeFakeChat] = []
    public var duckModeAutoLock = true
    public var duckModeLockDelay: Int = 5
    public var duckModeHideNotifications = true
    public var duckModeCustomFakeApp = ""

    // MARK: - Anti-Delete / Anti-Edit
    public var antiDeleteEnabled = true
    public var antiDeleteShowDeleted = true
    public var antiDeleteNotify = false
    public var antiDeleteSaveMedia = true
    public var antiEditEnabled = true
    public var antiEditShowOriginal = true
    public var antiEditNotify = false

    // MARK: - Chat Protection
    public var chatLockEnabled = false
    public var chatLockBiometry = true
    public var chatLockPasscode = ""
    public var chatLockAutoLockDelay: Int = 60
    public var chatLockHiddenFromRecents = true
    public var chatLockHiddenFromSearch = true
    public var chatLockShowInHiddenSection = true
    public var chatLockedChats: [Int64] = []

    // MARK: - Message Scheduler
    public var schedulerEnabled = true
    public var schedulerShowInMenu = true
    public var schedulerTimezone = TimeZone.current.identifier
    public var schedulerRecurring = false
    public var schedulerDefaultDelay: Int = 3600

    // MARK: - Custom Themes
    public var customThemeEnabled = false
    public var customThemeName = ""
    public var customThemeData: Data?
    public var customThemeAutoSwitch = false
    public var customThemeLightName = ""
    public var customThemeDarkName = ""
    public var customThemes: [CustomTheme] = []

    // MARK: - Advanced Folders
    public var advancedFoldersEnabled = false
    public var advancedFoldersSmartRules: [SmartFolderRule] = []
    public var advancedFoldersNested = true
    public var advancedFoldersColors: [Int64: String] = [:]
    public var advancedFoldersIcons: [Int64: String] = [:]
    public var advancedFoldersAutoSort = true
    public var advancedFoldersShowCounts = true

    // MARK: - User Scripts (Tampermonkey-style)
    public var userScriptsEnabled = false
    public var userScriptsAutoRun = true
    public var userScriptsSandboxed = true
    public var userScriptsAllowNetwork = false
    public var userScriptsAllowStorage = true
    public var userScriptsCustomScripts: [UserScript] = []
    public var userScriptsMarketplaceEnabled = false

    // MARK: - AyuSync (Cloud Sync)
    public var ayuSyncEnabled = false
    public var ayuSyncProvider = "icloud" // icloud, firebase, webdav, custom
    public var ayuSyncEndToEndEncryption = true
    public var ayuSyncEncryptionKey = ""
    public var ayuSyncAutoSync = true
    public var ayuSyncInterval: Int = 3600
    public var ayuSyncLastSync: Date?
    public var ayuSyncConflictResolution = "server" // server, local, merge
    public var ayuSyncCustomEndpoint = ""
    public var ayuSyncCustomToken = ""
    public var ayuSyncSyncSettings = true
    public var ayuSyncSyncThemes = true
    public var ayuSyncSyncScripts = true
    public var ayuSyncSyncFolders = true
    public var ayuSyncSyncHiddenChats = true
    public var ayuSyncSyncDrafts = true
    public var ayuSyncSyncBio = true
    public var ayuSyncSyncNotifications = false

    // MARK: - Telegram Passport / KYC
    public var passportEnabled = false
    public var passportEncryptedStorage = true
    public var passportAutoFill = true
    public var passportDocuments: [PassportDocument] = []
    public var passportTrustedBots: [Int64] = []
    public var passportShowInMenu = true

    // MARK: - Advanced Privacy
    public var advancedPrivacyEnabled = true
    public var advancedPrivacyAntiFingerprint = true
    public var advancedPrivacyRandomizeTiming = false
    public var advancedPrivacyFakeBattery = false
    public var advancedPrivacyFakeLocation = false
    public var advancedPrivacyFakeDeviceModel = ""
    public var advancedPrivacyFakeOSVersion = ""
    public var advancedPrivacyBlockTrackers = true
    public var advancedPrivacyClearCacheOnExit = false
    public var advancedPrivacySecureKeyboard = true

    // MARK: - Media Tools
    public var mediaToolsEnabled = true
    public var mediaToolsAutoSave = false
    public var mediaToolsCompressImages = false
    public var mediaToolsCompressQuality: Float = 0.8
    public var mediaToolsConvertHeic = true
    public var mediaToolsRemoveMetadata = true
    public var mediaToolsCustomWatermark = ""
    public var mediaToolsBatchDownload = true
    public var mediaToolsDownloadQuality = "original" // original, high, medium, low

    // MARK: - Notification Center
    public var notificationCenterEnabled = true
    public var notificationCenterGroupByChat = true
    public var notificationCenterShowPreview = true
    public var notificationCenterCustomSounds: [Int64: String] = [:]
    public var notificationCenterFilters: [NotificationFilter] = []
    public var notificationCenterQuickReply = true
    public var notificationCenterMarkRead = true
    public var notificationCenterBadgeCount = true

    // MARK: - Chat Enhancements
    public var chatEnhancementsEnabled = true
    public var chatEnhancementsPinToTop = true
    public var chatEnhancementsSwipeActions = true
    public var chatEnhancementsCustomSwipeActions: [SwipeAction] = []
    public var chatEnhancementsLongPressMenu = true
    public var chatEnhancementsBubbleStyles = true
    public var chatEnhancementsMessageTranslation = true
    public var chatEnhancementsLinkPreview = true
    public var chatEnhancementsRichFormatting = true
    public var chatEnhancementsCodeBlocks = true
    public var chatEnhancementsMathRendering = false
    public var chatEnhancementsMessageThreading = true

    // MARK: - Performance
    public var performanceMode = "balanced" // balanced, performance, battery
    public var performanceLimitFPS = false
    public var performanceMaxFPS: Int = 60
    public var performanceReduceAnimations = false
    public var performanceLowDataMode = false
    public var performanceCacheSize: Int64 = 500_000_000 // 500MB
    public var performancePreloadMedia = true
    public var performanceBackgroundRefresh = true

    // MARK: - Developer/Debug
    public var developerMode = false
    public var developerShowDebugMenu = false
    public var developerLogLevel = "info" // verbose, debug, info, warning, error
    public var developerNetworkInspector = false
    public var developerUIInspector = false
    public var developerPerformanceMonitor = false
    public var developerCrashReporter = false
    public var developerFeatureFlags: [String: Bool] = [:]

    public init() {}
}

public struct VoiceChangerPreset: Codable, Equatable {
    public let id: String
    public let name: String
    public let pitch: Float
    public let speed: Float
    public let formant: Float
    public let reverb: Float
    public let icon: String

    public init(id: String, name: String, pitch: Float, speed: Float, formant: Float, reverb: Float, icon: String) {
        self.id = id
        self.name = name
        self.pitch = pitch
        self.speed = speed
        self.formant = formant
        self.reverb = reverb
        self.icon = icon
    }
}

public struct DuckModeFakeChat: Codable, Equatable {
    public let id: Int64
    public let name: String
    public let lastMessage: String
    public let time: String
    public let avatar: String?
    public let unread: Int

    public init(id: Int64, name: String, lastMessage: String, time: String, avatar: String?, unread: Int) {
        self.id = id
        self.name = name
        self.lastMessage = lastMessage
        self.time = time
        self.avatar = avatar
        self.unread = unread
    }
}

public struct CustomTheme: Codable, Equatable {
    public let id: String
    public let name: String
    public let data: Data
    public let isDark: Bool
    public let author: String
    public let version: Int
    public let createdAt: Date
    public let updatedAt: Date

    public init(id: String, name: String, data: Data, isDark: Bool, author: String, version: Int) {
        self.id = id
        self.name = name
        self.data = data
        self.isDark = isDark
        self.author = author
        self.version = version
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}

public struct SmartFolderRule: Codable, Equatable {
    public let id: String
    public let name: String
    public let conditions: [FolderCondition]
    public let action: FolderAction
    public let enabled: Bool
    public let priority: Int

    public init(id: String, name: String, conditions: [FolderCondition], action: FolderAction, enabled: Bool, priority: Int) {
        self.id = id
        self.name = name
        self.conditions = conditions
        self.action = action
        self.enabled = enabled
        self.priority = priority
    }
}

public struct FolderCondition: Codable, Equatable {
    public enum ConditionType: String, Codable {
        case chatType, hasUnread, isMuted, isPinned, isArchived, contactName, messageContent, mediaType, dateRange, sender
    }
    public enum Operator: String, Codable {
        case equals, notEquals, contains, notContains, startsWith, endsWith, greaterThan, lessThan, inList, notInList
    }
    public let type: ConditionType
    public let `operator`: Operator
    public let value: String

    public init(type: ConditionType, `operator`: Operator, value: String) {
        self.type = type
        self.`operator` = `operator`
        self.value = value
    }
}

public struct FolderAction: Codable, Equatable {
    public enum ActionType: String, Codable {
        case moveToFolder, addLabel, markRead, mute, pin, archive, delete, forward, notify, runScript
    }
    public let type: ActionType
    public let folderId: Int64?
    public let label: String?
    public let scriptId: String?

    public init(type: ActionType, folderId: Int64? = nil, label: String? = nil, scriptId: String? = nil) {
        self.type = type
        self.folderId = folderId
        self.label = label
        self.scriptId = scriptId
    }
}

public struct UserScript: Codable, Equatable {
    public let id: String
    public let name: String
    public let description: String
    public let code: String
    public let matches: [String] // URL patterns
    public let excludeMatches: [String]
    public let runAt: String // document-start, document-end, document-idle
    public let grant: [String] // GM_* functions
    public let enabled: Bool
    public let version: String
    public let author: String
    public let homepage: String?
    public let updateURL: String?
    public let downloadURL: String?
    public let icon: String?
    public let icon64: String?
    public let namespace: String?
    public let unwrap: Bool
    public let noframes: Bool
    public let require: String?
    public let resource: [String: String]?

    public init(id: String, name: String, description: String, code: String, matches: [String], excludeMatches: [String], runAt: String, grant: [String], enabled: Bool, version: String, author: String, homepage: String? = nil, updateURL: String? = nil, downloadURL: String? = nil, icon: String? = nil, icon64: String? = nil, namespace: String? = nil, unwrap: Bool = false, noframes: Bool = false, require: String? = nil, resource: [String: String]? = nil) {
        self.id = id
        self.name = name
        self.description = description
        self.code = code
        self.matches = matches
        self.excludeMatches = excludeMatches
        self.runAt = runAt
        self.grant = grant
        self.enabled = enabled
        self.version = version
        self.author = author
        self.homepage = homepage
        self.updateURL = updateURL
        self.downloadURL = downloadURL
        self.icon = icon
        self.icon64 = icon64
        self.namespace = namespace
        self.unwrap = unwrap
        self.noframes = noframes
        self.require = require
        self.resource = resource
    }
}

public struct PassportDocument: Codable, Equatable {
    public let id: String
    public let type: String // personal_details, passport, driver_license, identity_card, internal_passport, address, utility_bill, bank_statement, rental_agreement, passport_registration, temporary_registration, phone_number, email
    public let name: String
    public let data: Data // Encrypted
    public let hash: String
    public let verified: Bool
    public let verifiedAt: Date?
    public let expiresAt: Date?
    public let issuedAt: Date?
    public let issuingAuthority: String?
    public let countryCode: String

    public init(id: String, type: String, name: String, data: Data, hash: String, verified: Bool, verifiedAt: Date? = nil, expiresAt: Date? = nil, issuedAt: Date? = nil, issuingAuthority: String? = nil, countryCode: String) {
        self.id = id
        self.type = type
        self.name = name
        self.data = data
        self.hash = hash
        self.verified = verified
        self.verifiedAt = verifiedAt
        self.expiresAt = expiresAt
        self.issuedAt = issuedAt
        self.issuingAuthority = issuingAuthority
        self.countryCode = countryCode
    }
}

public struct NotificationFilter: Codable, Equatable {
    public let id: String
    public let name: String
    public let conditions: [FolderCondition]
    public let action: FilterAction
    public let enabled: Bool

    public init(id: String, name: String, conditions: [FolderCondition], action: FilterAction, enabled: Bool) {
        self.id = id
        self.name = name
        self.conditions = conditions
        self.action = action
        self.enabled = enabled
    }
}

public struct FilterAction: Codable, Equatable {
    public enum ActionType: String, Codable {
        case allow, block, markRead, mute, customSound, forward, runScript
    }
    public let type: ActionType
    public let sound: String?
    public let scriptId: String?

    public init(type: ActionType, sound: String? = nil, scriptId: String? = nil) {
        self.type = type
        self.sound = sound
        self.scriptId = scriptId
    }
}

public struct SwipeAction: Codable, Equatable {
    public let id: String
    public let name: String
    public let icon: String
    public let color: String
    public let action: SwipeActionType
    public let direction: SwipeDirection
    public let enabled: Bool
    public let requiresConfirmation: Bool

    public init(id: String, name: String, icon: String, color: String, action: SwipeActionType, direction: SwipeDirection, enabled: Bool, requiresConfirmation: Bool) {
        self.id = id
        self.name = name
        self.icon = icon
        self.color = color
        self.action = action
        self.direction = direction
        self.enabled = enabled
        self.requiresConfirmation = requiresConfirmation
    }
}

public enum SwipeActionType: String, Codable {
    case markRead, markUnread, mute, unmute, pin, unpin, archive, unarchive, delete, forward, reply, copy, translate, speak, schedule, remind, runScript
}

public enum SwipeDirection: String, Codable {
    case left, right, both
}

public extension AyuGramSettings {
    var proFeatures: AyuGramProFeatureFlags {
        return AyuGramProFeatures.shared.value
    }

    func updateProFeatures(_ transform: (inout AyuGramProFeatureFlags) -> Void) {
        AyuGramProFeatures.shared.update(transform)
    }
}