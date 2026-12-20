typedef bool b;
[Setting name="Enabled"] b d = true;
[Setting name="Hide with game UI"] b e = false;
[Setting name="Override color"] b f=false;
[Setting name="Color" color] vec3 g(1);
[Setting name="Override trigram"] b i = false;
[Setting name="Trigram text"] string j = "ABC";
[Setting name="Hide trigram"] b n = false;
[Setting name="Override number"] b o = false;
[Setting name="Number text"] string q = "DE";
[Setting name="Hide number"] b r = false;
[Setting name="Hide on other cars"] b s = false;
[Setting name="Hide on other cars with game UI"] b u = false;
uint16 O = Reflection::GetType("CSceneVehicleVisState").GetMember("GroundDist").Offset - 12;
Dev::HookInfo@ k;
string m;
void Main() {
    auto p = Dev::FindPattern("f3 0f 10 52 ?? 4c 8b da f3 0f 59 15 ?? ?? ?? ?? 4c 8b d1");
    if (p == 0) throw("");
    @k = Dev::Hook(p, 0, "H");
    auto a = cast<CTrackMania>(GetApp());
    while (true) {
        yield();
        try {
            m = (a.Network.IsMultiInternet
                ? cast<CSmScriptPlayer>(cast<CSmPlayer>(
                    a.CurrentPlayground.GameTerminals[0].ControlledPlayer
                ).ScriptAPI).Dossard_Number
                : ""
            ) + a.CurrentProfile.User_Trigram;
        } catch { }
    }
}
void OnDestroyed() {
    if (k !is null) Dev::Unhook(k);
}
void H (uint64 rdx) {
    rdx += O;
    auto a = cast<CTrackMania>(GetApp());
    if (!d || a.CurrentPlayground is null) return;
    if (m != (a.Network.IsMultiInternet ? Dev::ReadCString(rdx, 5) : Dev::ReadCString(rdx + 2, 3))) {
        if (s || u && !UI::IsGameUIVisible()) Dev::WriteCString(rdx, "     ");
        return;
    }
    W(rdx + 2, 3, n, i, j);
    W(rdx, 2, r, o, q);
    if (f) {
        Dev::Write(rdx + 8, uint8(g.x * 255));
        Dev::Write(rdx + 9, uint8(g.y * 255));
        Dev::Write(rdx + 10, uint8(g.z * 255));
    }
}
void W(uint64 p, int l, b h, b c, string _) {
    if (h || e && !UI::IsGameUIVisible()) Dev::WriteCString(p, Text::Repeat(" ", l));
    else if (c) Dev::WriteCString(p, (_ + Text::Repeat(" ", Math::Max(0, l - _.Length))).SubStr(0, l));
}
