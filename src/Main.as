const uint64 O_NUM = Reflection::GetType("CSceneVehicleVisState").GetMember("GroundDist").Offset - 0xc;
const uint64 O_TRI = O_NUM + 0x2;
const uint64 O_COL = O_NUM + 0x8;

[Setting category="General"   name="IsEnabled"]         bool   Setting_isEnabled                = true;
[Setting category="General"   name="Override color"]    bool   Setting_colorOverride            = false;
[Setting category="General"   name="Color" color]       vec3   Setting_color(1.0f);
[Setting category="General"   name="Hide with game UI"] bool   Setting_hideInterface            = false;
[Setting category="Trigram"   name="Text override"]     bool   Setting_triOverride              = false;
[Setting category="Trigram"   name="Text"]              string Setting_triText                  = "ABC";
[Setting category="Trigram"   name="Hide"]              bool   Setting_triHidden                = false;
[Setting category="Number"    name="Text override"]     bool   Setting_numOverride              = false;
[Setting category="Number"    name="Text"]              string Setting_numText                  = "DE";
[Setting category="Number"    name="Hide"]              bool   Setting_numHidden                = false;
[Setting category="Opponents" name="Hide"]              bool   Setting_hideOpponents            = false;
[Setting category="Opponents" name="Hide with game UI"] bool   Setting_hideOpponentsOnInterface = false;

Dev::HookInfo@ g_hook;
string         g_localDossard;

void Main() {
    uint64 ptr = Dev::FindPattern("f3 0f 10 52 ?? 4c 8b da f3 0f 59 15 ?? ?? ?? ?? 4c 8b d1");
    if (ptr == 0x0) { error("bad pattern"); return; }
    @g_hook = Dev::Hook(ptr, 0x0, "Hook", Dev::PushRegisters::SSE);
    auto App = cast<CTrackMania>(GetApp());
    while (true) {
        yield();
        try {
            string trigram = App.UserManagerScript.Users[0].Config.User_Trigram;
            if (trigram == "") trigram = App.MenuManager.MenuCustom_CurrentManiaApp.LocalUser.Trigram;
            g_localDossard = (App.Network.IsMultiInternet ? cast<CSmScriptPlayer>(cast<CSmPlayer>(
                App.CurrentPlayground.GameTerminals[0].ControlledPlayer).ScriptAPI).Dossard_Number : "") + trigram;
        } catch {}
    }
}

void OnDestroyed() { if (g_hook !is null) Dev::Unhook(g_hook); }

void Hook(uint64 rdx) {
    auto App = cast<CTrackMania>(GetApp());
    if (!Setting_isEnabled || App.CurrentPlayground is null) return;
    string dossard = App.Network.IsMultiInternet ? Dev::ReadCString(rdx + O_NUM, 5) : Dev::ReadCString(rdx + O_TRI, 3);
    if (g_localDossard != dossard) {
        if (Setting_hideOpponents || (Setting_hideOpponentsOnInterface && !UI::IsGameUIVisible()))
            Dev::WriteCString(rdx + O_NUM, "     ");
        return;
    }
    Write(rdx + O_TRI, 3, Setting_triHidden, Setting_triOverride, Setting_triText);
    Write(rdx + O_NUM, 2, Setting_numHidden, Setting_numOverride, Setting_numText);
    if (Setting_colorOverride) {
        Dev::Write(rdx + O_COL, uint8(Setting_color.x * 255.0f));
        Dev::Write(rdx + O_COL + 0x1, uint8(Setting_color.y * 255.0f));
        Dev::Write(rdx + O_COL + 0x2, uint8(Setting_color.z * 255.0f));
    }
}

void Write(uint64 ptr, int len, bool hide, bool useText, const string&in text) {
    if (hide || Setting_hideInterface && !UI::IsGameUIVisible()) Dev::WriteCString(ptr, Text::Repeat(" ", len));
    else if (useText)
        Dev::WriteCString(ptr, (text + Text::Repeat(" ", Math::Max(0, len - text.Length))).SubStr(0, len));
}
