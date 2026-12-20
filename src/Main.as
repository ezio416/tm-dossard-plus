uint64 O = Reflection::GetType("CSceneVehicleVisState").GetMember("GroundDist").Offset - 0xc;
[Setting name="Enabled"] bool Setting_isEnabled = true;
[Setting name="Hide with game UI"] bool Setting_hideInterface = false;
[Setting name="Override color"] bool Setting_colorOverride = false;
[Setting name="Color" color] vec3 Setting_color(1.0f);
[Setting name="Override trigram"] bool Setting_triOverride = false;
[Setting name="Trigram text"] string Setting_triText = "ABC";
[Setting name="Hide trigram"] bool Setting_triHidden = false;
[Setting name="Override number"] bool Setting_numOverride = false;
[Setting name="Number text"] string Setting_numText = "DE";
[Setting name="Hide number"] bool Setting_numHidden = false;
[Setting name="Hide on other cars"] bool Setting_hideOpponents = false;
[Setting name="Hide on other cars with game UI"] bool Setting_hideOpponentsOnInterface = false;
Dev::HookInfo@ hook;
string me;
void Main() {
    uint64 p = Dev::FindPattern("f3 0f 10 52 ?? 4c 8b da f3 0f 59 15 ?? ?? ?? ?? 4c 8b d1");
    if (p == 0x0) { error("bad pattern"); return; }
    @hook = Dev::Hook(p, 0, "Hook", Dev::PushRegisters::SSE);
    auto App = cast<CTrackMania>(GetApp());
    while (true) {
        yield();
        try {
            string tri = App.UserManagerScript.Users[0].Config.User_Trigram;
            if (tri == "") tri = App.MenuManager.MenuCustom_CurrentManiaApp.LocalUser.Trigram;
            me = (App.Network.IsMultiInternet ? cast<CSmScriptPlayer>(cast<CSmPlayer>(
                App.CurrentPlayground.GameTerminals[0].ControlledPlayer).ScriptAPI).Dossard_Number : "") + tri;
        } catch {}
    }
}
void OnDestroyed() { if (hook !is null) Dev::Unhook(hook); }
void Hook(uint64 rdx) {
    auto App = cast<CTrackMania>(GetApp());
    if (!Setting_isEnabled || App.CurrentPlayground is null) return;
    if (me != (App.Network.IsMultiInternet ? Dev::ReadCString(rdx + O, 5) : Dev::ReadCString(rdx + O+2, 3))) {
        if (Setting_hideOpponents || Setting_hideOpponentsOnInterface && !UI::IsGameUIVisible()) Dev::WriteCString(rdx + O, "     ");
        return;
    }
    Write(rdx + O+2, 3, Setting_triHidden, Setting_triOverride, Setting_triText);
    Write(rdx + O, 2, Setting_numHidden, Setting_numOverride, Setting_numText);
    if (Setting_colorOverride) {
        Dev::Write(rdx + O+8, uint8(Setting_color.x * 255));
        Dev::Write(rdx + O+8 + 1, uint8(Setting_color.y * 255));
        Dev::Write(rdx + O+8 + 2, uint8(Setting_color.z * 255));
    }
}
void Write(uint64 p, int len, bool hide, bool custom, string _text) {
    if (hide || Setting_hideInterface && !UI::IsGameUIVisible()) Dev::WriteCString(p, Text::Repeat(" ", len));
    else if (custom) Dev::WriteCString(p, (_text + Text::Repeat(" ", Math::Max(0, len - _text.Length))).SubStr(0, len));
}
