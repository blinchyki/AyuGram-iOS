import Foundation
import Display
import AccountContext
import ChatListUI

func ayuGramSettingsOpenHiddenVault(context: AccountContext, push: @escaping (ViewController) -> Void, present: @escaping (ViewController) -> Void) {
    ayuGramOpenHiddenVault(context: context, push: push, present: present)
}

func ayuGramSettingsVaultBiometryName(locale: String) -> String {
    return ayuGramVaultBiometryName(locale: locale)
}
