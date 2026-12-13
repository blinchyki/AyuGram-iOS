import _ayu
import _ayu_java
from ui.alert import AlertDialogBuilder


def notify(listener, method, *args):
    if listener is None:
        return
    fn = listener if callable(listener) else getattr(listener, method, None)
    if callable(fn) and not isinstance(fn, (_ayu_java.Phantom, _ayu_java.PhantomMeta)):
        _ayu.guard(fn, *args)


class _Supported(_ayu_java.PhantomMeta):
    def __bool__(cls):
        return True


class View(_ayu_java.Phantom, metaclass=_Supported):
    VISIBLE = 0
    INVISIBLE = 4
    GONE = 8

    def __init__(self, context=None, *args):
        self.context = context
        self.children = []
        self.click = None
        self.text = ""
        self.detail = ""
        self.hint = ""
        self.description = ""
        self.visible = True
        self.enabled = True

    def __bool__(self):
        return True

    def getContext(self):
        return self.context

    def setVisibility(self, visibility):
        self.visible = visibility == self.VISIBLE

    def setEnabled(self, enabled, *args):
        self.enabled = bool(enabled)

    def isEnabled(self):
        return self.enabled

    def setContentDescription(self, text):
        self.description = str(text or "")[:120]

    def setOnClickListener(self, listener):
        self.click = listener

    def performClick(self):
        if self.enabled and self.click is not None:
            notify(self.click, "onClick", self)
            return True
        return False


class Layout(View):
    VERTICAL = 1
    HORIZONTAL = 0

    def addView(self, child, *args):
        if not isinstance(child, View) or child is self or len(self.children) >= 64:
            return
        if args and type(args[0]) is int and 0 <= args[0] < len(self.children):
            self.children.insert(args[0], child)
        else:
            self.children.append(child)

    def getChildCount(self):
        return len(self.children)

    def getChildAt(self, index):
        return self.children[index] if 0 <= index < len(self.children) else None

    def removeAllViews(self):
        self.children.clear()

    def removeView(self, child):
        if child in self.children:
            self.children.remove(child)


class _Text(str):
    def toString(self):
        return str(self)


class TextView(View):
    def setText(self, text, *args):
        self.text = str(text if text is not None else "")[:4000]

    def getText(self):
        return _Text(self.text)

    def setHint(self, hint):
        self.hint = str(hint or "")[:160]


class EditText(TextView):
    pass


class Toggle(TextView):
    def __init__(self, *args):
        super().__init__(*args)
        self.checked = False
        self.changed = None

    def isChecked(self):
        return self.checked

    def setChecked(self, value, *args):
        if self.checked != bool(value):
            self.checked = bool(value)
            notify(self.changed, "onCheckedChanged", self, self.checked)

    def setOnCheckedChangeListener(self, listener):
        self.changed = listener

    def performClick(self):
        if not self.enabled:
            return False
        self.setChecked(not self.checked)
        super().performClick()
        return True


class SettingsCell(TextView):
    def setValue(self, value, *args):
        self.detail = str(value or "")[:400]

    def setTextAndValue(self, text, value, *args):
        self.setText(text)
        self.setValue(value)

    setTextAndIcon = TextView.setText
    setTextAndValueAndIcon = setTextAndValue


class CheckCell(Toggle, SettingsCell):
    def setTextAndCheck(self, text, checked, *args):
        self.setTextAndValueAndCheck(text, None, checked)

    def setTextAndValueAndCheck(self, text, value, checked, *args):
        self.setTextAndValue(text, value)
        self.setChecked(checked)

    def performClick(self):
        if self.click is not None:
            return View.performClick(self)
        return super().performClick()


def rows(view):
    pending = [(view, None)]
    seen = set()
    result = []
    while pending and len(seen) < 96:
        item, group = pending.pop()
        if not isinstance(item, View) or not item.visible or id(item) in seen:
            continue
        seen.add(id(item))
        text = item.text or item.description
        if item.detail:
            text = (text + " · " + item.detail) if text else item.detail
        if isinstance(item, EditText):
            text = item.hint or item.description or "✎"
        elif isinstance(item, Toggle):
            text = ("✓ " if item.checked else "○ ") + (text or item.hint)
        if item.enabled and (item.click is not None or isinstance(item, (EditText, Toggle))):
            group = len(result)
            result.append((text[:120], item))
        elif text and group is not None:
            previous, action = result[group]
            result[group] = ((previous + " " + text).strip()[:120], action)
        elif text:
            result.append((text[:1000], None))
        pending.extend((child, group) for child in reversed(item.children[:64]))
    return [(label, item) for label, item in result if label.strip()]


class Dialog(AlertDialogBuilder):
    def __init__(self, context=None, *args):
        super().__init__(context)

    def setTitle(self, title, *args):
        return self.set_title(title)

    def setItems(self, items, *args):
        return self.set_items(items, args[-1] if args else None)

    def setCustomView(self, view, *args):
        return self.set_view(view)

    setView = setCustomView
    setContentView = setCustomView
    setMessage = AlertDialogBuilder.set_message
    setPositiveButton = AlertDialogBuilder.set_positive_button
    setNeutralButton = AlertDialogBuilder.set_neutral_button
    setNegativeButton = AlertDialogBuilder.set_negative_button
    setCancelable = AlertDialogBuilder.set_cancelable
    setCanceledOnTouchOutside = AlertDialogBuilder.set_canceled_on_touch_outside
    setOnDismissListener = AlertDialogBuilder.set_on_dismiss_listener
    setOnCancelListener = AlertDialogBuilder.set_on_cancel_listener
    getContext = AlertDialogBuilder.get_context
    getDialog = AlertDialogBuilder.get_dialog
    isShowing = AlertDialogBuilder.is_showing


Dialog.Builder = Dialog


class Fragment(View):
    def getParentActivity(self):
        return self

    def getContext(self):
        return self

    def showDialog(self, dialog, *args):
        if isinstance(dialog, AlertDialogBuilder):
            return dialog.show()
        _ayu.log("warn", "This Android dialog is not supported on iOS")


class Toast:
    LENGTH_SHORT = 0
    LENGTH_LONG = 1

    @classmethod
    def makeText(cls, context, text, duration=0):
        toast = cls()
        toast.text = str(text)[:600]
        return toast

    def show(self):
        _ayu.call_quiet("ui.androidToast", self.text)


def install():
    register = _ayu_java._set
    register("android.view.View", View)
    register("org.telegram.ui.ActionBar.BaseFragment", Fragment)
    register("android.widget.Toast", Toast)
    for name in ("LinearLayout", "FrameLayout", "ScrollView", "RelativeLayout"):
        register("android.widget." + name, Layout)
    for name in ("TextView", "Button"):
        register("android.widget." + name, TextView)
    for name in ("Switch", "CheckBox", "ToggleButton"):
        register("android.widget." + name, Toggle)
    register("android.widget.EditText", EditText)
    register("org.telegram.ui.Components.EditTextBoldCursor", EditText)
    register("org.telegram.ui.Components.Switch", Toggle)
    for name in ("TextSettingsCell", "TextDetailSettingsCell"):
        register("org.telegram.ui.Cells." + name, SettingsCell)
    for name in ("HeaderCell", "TextInfoPrivacyCell"):
        register("org.telegram.ui.Cells." + name, TextView)
    register("org.telegram.ui.Cells.TextCheckCell", CheckCell)
    for name in ("android.app.AlertDialog", "androidx.appcompat.app.AlertDialog", "org.telegram.ui.ActionBar.AlertDialog", "org.telegram.ui.ActionBar.BottomSheet"):
        register(name, Dialog)
        _ayu_java._special[name + ".Builder"] = Dialog
