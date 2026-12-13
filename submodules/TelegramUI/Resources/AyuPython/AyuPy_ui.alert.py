import _ayu


class AlertDialogBuilder:
    ALERT_TYPE_MESSAGE = 0
    ALERT_TYPE_SPINNER = 1
    ALERT_TYPE_LOADING = 2
    ALERT_TYPE_SPINNER_DETAIL = 3
    BUTTON_POSITIVE = -1
    BUTTON_NEGATIVE = -2
    BUTTON_NEUTRAL = -3

    def __init__(self, context=None, progress_style=0, resources_provider=None):
        self.context = context
        self.progress_style = progress_style
        self.title = ""
        self.message = ""
        self.buttons = []
        self.items = None
        self.items_listener = None
        self.red = set()
        self.cancelable = True
        self.on_dismiss = None
        self.on_cancel = None
        self.showing = False
        self.view = None
        self.revision = 0

    def get_context(self):
        return self.context

    def get_dialog(self):
        return self

    def set_title(self, title):
        self.title = "" if title is None else str(title)
        return self

    def set_message(self, message):
        self.message = "" if message is None else str(message)
        return self

    def set_message_text_view_clickable(self, clickable):
        return self

    def _button(self, which, text, listener):
        self.buttons = [b for b in self.buttons if b[0] != which]
        self.buttons.append((which, str(text), listener))
        return self

    def set_positive_button(self, text, listener=None):
        return self._button(self.BUTTON_POSITIVE, text, listener)

    def set_negative_button(self, text, listener=None):
        return self._button(self.BUTTON_NEGATIVE, text, listener)

    def set_neutral_button(self, text, listener=None):
        return self._button(self.BUTTON_NEUTRAL, text, listener)

    def make_button_red(self, button_type):
        self.red.add(button_type)
        return self

    def set_on_back_button_listener(self, listener):
        return self

    def set_view(self, view, height=-2):
        self.view = view
        return self

    def set_items(self, items, listener=None, icons=None):
        self.items = []
        for item in items or []:
            if len(self.items) == 96:
                break
            self.items.append(str(item)[:120])
        self.items_listener = listener
        return self

    def set_on_dismiss_listener(self, listener):
        self.on_dismiss = listener
        return self

    def set_on_cancel_listener(self, listener):
        self.on_cancel = listener
        return self

    def set_cancelable(self, cancelable):
        self.cancelable = bool(cancelable)
        return self

    def set_canceled_on_touch_outside(self, value):
        return self

    def set_top_image(self, *args):
        return self

    def set_top_drawable(self, *args):
        return self

    def set_top_animation(self, *args, **kwargs):
        return self

    def set_top_animation_is_new(self, *args):
        return self

    def set_dim_enabled(self, *args):
        return self

    def set_dialog_button_color_key(self, *args):
        return self

    def set_blurred_background(self, *args, **kwargs):
        return self

    def create(self):
        return self

    def is_showing(self):
        return self.showing

    def dismiss(self):
        if self.showing:
            from _ayu_ui import notify
            self.showing = False
            self.revision += 1
            notify(self.on_dismiss, "onDismiss", self)

    def show(self):
        if self.showing:
            return self
        self.showing = True
        if self.progress_style != self.ALERT_TYPE_MESSAGE:
            if self.title or self.message:
                _ayu.call_quiet("ui.toast", self.title or self.message)
            return self
        self._present(0)
        return self

    def _present(self, page):
        from _ayu_ui import Dialog, EditText, Toggle, notify, rows
        self.revision += 1
        revision = self.revision
        adapted = self.view is not None or isinstance(self, Dialog)
        text = [self.message[:4000]]
        entries = []
        if self.view is not None:
            converted = rows(self.view)
            if not converted:
                _ayu.log("warn", "No supported controls in this Android view")
            for label, item in converted:
                if item is None:
                    text.append(label)
                else:
                    entries.append((label, "view", item))
        for index, item in enumerate(self.items or []):
            entries.append((item, "item", index))
        order = {self.BUTTON_POSITIVE: 0, self.BUTTON_NEUTRAL: 1, self.BUTTON_NEGATIVE: 2}
        buttons = [(label, "button", (which, listener)) for which, label, listener in sorted(self.buttons[:3], key=lambda b: order.get(b[0], 3))]
        if not buttons and (not entries or any(e[1] == "view" and isinstance(e[2], (EditText, Toggle)) for e in entries)):
            buttons.append(("OK", "button", (self.BUTTON_POSITIVE, None)))
        limit = (6 if adapted else 10) - len(buttons)
        page = min(max(0, page), max(0, (len(entries) - 1) // limit))
        actions = entries[page * limit:(page + 1) * limit]
        if page:
            actions.append(("‹", "page", page - 1))
        if len(entries) > (page + 1) * limit:
            actions.append(("›", "page", page + 1))
        actions.extend(buttons)
        reds = [i for i, a in enumerate(actions) if a[1] == "button" and a[2][0] in self.red]

        def active():
            return self.showing and self.revision == revision

        def done(value, error=None):
            if not active():
                return
            if error:
                _ayu.log("warn", error)
                self.dismiss()
                return
            index = value if isinstance(value, int) else -1
            if not 0 <= index < len(actions):
                notify(self.on_cancel, "onCancel", self)
                self.dismiss()
                return
            label, kind, target = actions[index]
            if kind == "page":
                self._present(target)
                return
            if kind == "view":
                if isinstance(target, EditText):
                    def edited(result, failure=None):
                        if not active():
                            return
                        if failure:
                            _ayu.log("warn", failure)
                            self.dismiss()
                            return
                        if result is not None:
                            target.setText(result)
                        self._present(page)
                    _ayu.call_async("ui.androidPrompt", [label, {"value": target.text, "placeholder": target.hint}], edited)
                    return
                target.performClick()
                if isinstance(target, Toggle) and active():
                    self._present(page)
                    return
            elif kind == "item":
                notify(self.items_listener, "onClick", self, target)
            elif kind == "button":
                notify(target[1], "onClick", self, target[0])
            if active():
                self.dismiss()
        options = {"title": self.title[:160], "text": "\n".join(t for t in text if t)[:4000], "buttons": [a[0][:120] for a in actions], "destructive": reds, "cancel": self.cancelable}
        _ayu.call_async("ui.androidDialog" if adapted else "ui.dialog", [options], done)
