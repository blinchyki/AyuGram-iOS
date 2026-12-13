import importlib.util
from pathlib import Path
import tempfile
import unittest


spec = importlib.util.spec_from_file_location('ayugram_history_checks', Path(__file__).resolve().parents[1] / 'ayugram_history_checks.py')
checks = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checks)


class OwnerBadgeChecksTests(unittest.TestCase):
    fixture = '''
    func layout() {
        return ChatMessageBubbleItemNode.applyLayout(
                ayuBadgeKind: ayuBadge,
        )
    }
    private static func applyLayout(
        ayuBadgeKind: String?,
    ) -> Void {
        strongSelf.ayuOwnerBadge.isHidden = true
        if let nameNode = nameNodeSizeApply.1() {
            strongSelf.ayuOwnerBadge.isHidden = ayuBadgeKind == nil || nameNode.bounds.width == 0
            if !strongSelf.ayuOwnerBadge.isHidden {
                strongSelf.clippingNode.view.addSubview(strongSelf.ayuOwnerBadge)
            }
            if boostCount > 0 {}
        }
    }
'''

    def generate(self, text):
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory)
            bubble = source / 'submodules/TelegramUI/Components/Chat/ChatMessageBubbleItemNode/Sources/ChatMessageBubbleItemNode.swift'
            bubble.parent.mkdir(parents=True)
            bubble.write_text(text)
            return checks.owner_badge_test_code(source)

    def test_native_check_uses_production_badge_body(self):
        code = self.generate(self.fixture)
        self.assertIn('static func applyLayout(ayuBadgeKind: String?,', code)
        self.assertIn('Self.applyLayout(ayuBadgeKind: ayuBadge,', code)
        self.assertIn('strongSelf.ayuOwnerBadge.isHidden = ayuBadgeKind == nil || nameNode.bounds.width == 0', code)

    def test_missing_badge_kind_parameter_or_argument_fails_before_build(self):
        for line in ['        ayuBadgeKind: String?,\n', '                ayuBadgeKind: ayuBadge,\n']:
            with self.subTest(line=line):
                with self.assertRaisesRegex(ValueError, 'pass its badge kind'):
                    self.generate(self.fixture.replace(line, ''))

    def test_reused_bubble_without_author_must_clear_badge(self):
        with self.assertRaisesRegex(ValueError, 'reused bubble'):
            self.generate(self.fixture.replace('        strongSelf.ayuOwnerBadge.isHidden = true\n', ''))

    def test_missing_visibility_guard_fails_before_build(self):
        for condition in ['ayuBadgeKind == nil || ', ' || nameNode.bounds.width == 0']:
            with self.subTest(condition=condition):
                with self.assertRaisesRegex(ValueError, 'absent badge kind or a zero-width author name'):
                    self.generate(self.fixture.replace(condition, ''))
