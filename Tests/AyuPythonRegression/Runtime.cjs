const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const dir = path.resolve(__dirname, "../../submodules/TelegramUI/Resources/AyuPython");
const read = file => fs.readFileSync(path.join(dir, file), "utf8");
const names = fs.readdirSync(dir).filter(f => /^AyuPy_.*\.py$/.test(f)).map(f => f.slice(6, -3));
const modules = JSON.stringify(Object.fromEntries(names.map(name =>
    [name, [read("AyuPy_" + name + ".py"), Number(names.some(n => n.startsWith(name + ".")))]]
)));

const plugin = `
import time
from base_plugin import BasePlugin
from android.widget import LinearLayout, TextView, Button, Switch, EditText, Toast
from android_utils import OnClickListener
from client_utils import get_last_fragment
from hook_utils import find_class
from java import jclass, dynamic_proxy
from org.telegram.ui.ActionBar import AlertDialog
from org.telegram.ui.Cells import TextCheckCell, TextDetailSettingsCell, TextSettingsCell, HeaderCell, TextInfoPrivacyCell
from ui.alert import AlertDialogBuilder
from ui.settings import Custom, Text

class Listener(dynamic_proxy(jclass("android.content.DialogInterface$OnClickListener"))):
    def onClick(self, dialog, index):
        print("picked", index)

class Test(BasePlugin):
    def on_plugin_load(self):
        fragment = get_last_fragment()
        activity = fragment.getParentActivity()
        assert time.time() > 0 and fragment and activity and Button
        assert find_class("android.widget.Switch") is Switch
        assert not find_class("unsupported.AndroidOnly")()
        layout = LinearLayout(activity)
        layout.setOrientation(LinearLayout.VERTICAL)
        desc = TextView(activity)
        desc.setText("Hello")
        layout.addView(desc)
        hidden = TextView(activity)
        hidden.setText("Hidden")
        hidden.setVisibility(hidden.GONE)
        layout.addView(hidden)
        toggle = Switch(activity)
        toggle.setText("Choice")
        toggle.setOnCheckedChangeListener(lambda view, checked: print("changed", checked))
        layout.addView(toggle)
        entry = EditText(activity)
        entry.setHint("Input")
        entry.setText("Start")
        layout.addView(entry)
        row = LinearLayout(activity)
        label = TextView(activity)
        label.setText("Apply")
        row.addView(label)
        row.setOnClickListener(OnClickListener(lambda view: Toast.makeText(activity, str(toggle.isChecked()) + entry.getText().toString(), 0).show()))
        layout.addView(row)
        row.addView(layout)
        sheet = jclass("org.telegram.ui.ActionBar.BottomSheet$Builder")(activity)
        sheet.setTitle("Title").setCustomView(layout)
        sheet.setPositiveButton("Done", lambda d, w: print("done", w))
        sheet.setOnDismissListener(lambda d: print("dismissed"))
        fragment.showDialog(sheet.create())

    def create_settings(self):
        button = Button()
        button.setText("Click")
        button.setOnClickListener(lambda view: print("clicked"))
        return [
            Custom(text="Custom", view=button),
            Text("Choose", on_click=lambda v: AlertDialog.Builder(v.getContext()).setItems(range(200), Listener()).show()),
            Text("Plain", on_click=lambda v: AlertDialogBuilder().set_message("Plain").set_positive_button("OK", Listener()).show()),
            Text("Cancel", on_click=lambda v: AlertDialog.Builder(None).setOnCancelListener(lambda d: print("cancelled")).show()),
            Text("Cells", on_click=self.cells)
        ]

    def cells(self, view):
        layout = LinearLayout()
        header = HeaderCell()
        header.setText("Settings")
        detail = TextDetailSettingsCell()
        detail.setTextAndValue("Theme", "Blue", False)
        info = TextInfoPrivacyCell()
        info.setText("About")
        option = TextCheckCell()
        option.setTextAndValueAndCheck("Sound", "Bells", True, False, False)
        option.setOnClickListener(lambda v: v.setChecked(not v.isChecked()))
        apply = TextSettingsCell()
        apply.setTextAndValue("Save", "Now", False)
        apply.setOnClickListener(lambda v: print("saved", option.isChecked()))
        for cell in (header, detail, option, apply, info):
            layout.addView(cell)
        AlertDialogBuilder().set_view(layout).show()
`;

function run(legacy, cache, incompleteBoot = false) {
    const logs = [], pending = [], toasts = [];
    const context = vm.createContext({ __ayu: {
        timer() {},
        log: (level, text) => logs.push([level, text]),
        call(name, raw) {
            if (name === "ui.androidToast") toasts.push(...JSON.parse(raw));
            return JSON.stringify({value: name === "sdk.host" ? {language: "en", me: 0} : null});
        },
        callAsync: (name, raw, id) => pending.push({name, args: JSON.parse(raw), id})
    }});
    if (legacy) vm.runInContext("delete Set.prototype.difference", context);
    const original = vm.runInContext("Set.prototype.difference", context);
    for (const name of ["Env", "Brython", "Stdlib", "Host"]) {
        const filename = "AyuPython" + name + ".js";
        vm.runInContext(read(filename), context, {filename});
    }
    if (original) assert.equal(vm.runInContext("Set.prototype.difference", context), original);
    assert.equal(vm.runInContext("Array.from(new Set([1,2,3]).difference(new Set([2]))).join(',')", context), "1,3");
    if (incompleteBoot) {
        const partial = JSON.parse(modules);
        partial._ayu[0] = partial._ayu[0].replace('state["booted"] = True', 'return');
        assert.equal(context.__ayuPyBoot(JSON.stringify(partial), cache), "failed");
        return;
    }
    assert.equal(context.__ayuPyBoot(modules, cache), "ok");
    const load = JSON.parse(context.__ayuPyLoad(plugin, '{"id":"test","name":"Test"}'));
    assert.deepEqual(load, {ok: true, settings: true, error: null}, JSON.stringify(logs));
    const check = (name, value, error = "") => {
        const call = pending.shift();
        assert.equal(call?.name, name, JSON.stringify(logs));
        if (call.args[0].buttons) assert.ok(call.args[0].buttons.length <= 12);
        context.__ayuResolve(call.id, JSON.stringify({value}), error);
        return call.args;
    };
    const dialog = index => check("ui.androidDialog", index)[0];
    const click = index => context.__ayuPySettingClicked(JSON.stringify([index]));
    const first = dialog(0);
    assert.equal(first.text, "Hello");
    assert.deepEqual(first.buttons, ["○ Choice", "Input", "Apply", "Done"]);
    assert.equal(dialog(1).buttons[0], "✓ Choice");
    assert.deepEqual(check("ui.androidPrompt", "typed"), ["Input", {value: "Start", placeholder: "Input"}]);
    dialog(2);
    assert.deepEqual(toasts, ["Truetyped"]);
    assert.equal(JSON.parse(context.__ayuPySettings("[]"))[0].clickable, true);
    click(0);
    assert.deepEqual(dialog(0).buttons, ["Click"]);
    click(1);
    assert.equal(dialog(6).buttons.at(-1), "›");
    assert.equal(dialog(2).buttons[2], "8");
    click(2);
    assert.equal(check("ui.dialog", 0)[0].text, "Plain");
    click(3);
    dialog(-1);
    click(4);
    const cells = dialog(0);
    assert.equal(cells.text, "Settings\nTheme · Blue\nAbout");
    assert.deepEqual(cells.buttons, ["✓ Sound · Bells", "Save · Now", "OK"]);
    assert.equal(dialog(1).buttons[0], "○ Sound · Bells");
    click(0);
    check("ui.androidDialog", null, "Dialog unavailable");
    assert.deepEqual(logs, [
        ["info", "changed True"], ["info", "dismissed"], ["info", "clicked"],
        ["info", "picked 8"], ["info", "picked -1"], ["info", "cancelled"], ["info", "saved False"],
        ["warn", "Dialog unavailable"]
    ]);
    click(0);
    context.__ayuPyUnload();
    dialog(0);
    assert.equal(logs.length, 8);
    assert.equal(pending.length, 0);
    const failure = JSON.parse(context.__ayuPyLoad(`
from base_plugin import BasePlugin
class Failed(BasePlugin):
    def on_plugin_load(self):
        raise RuntimeError("startup failed")
`, '{"id":"failed","name":"Failed"}'));
    assert.equal(failure.ok, false);
    assert.match(failure.error, /startup failed/);
    context.__ayuPyUnload();
    const retry = JSON.parse(context.__ayuPyLoad(`
from base_plugin import BasePlugin
class Recovered(BasePlugin):
    pass
`, '{"id":"failed","name":"Retry"}'));
    assert.equal(retry.ok, true);
    context.__ayuPyUnload();
}

run(true, read("AyuPythonCache.json"));
run(false, "");
run(true, read("AyuPythonCache.json"), true);
console.log("Brython startup and Android UI adapters passed");
