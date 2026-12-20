const uint64 O_NUM = Reflection::GetType("CSceneVehicleVisState").GetMember("GroundDist").Offset - 0xc;
const uint64 O_TRI = O_NUM + 0x2;
const uint64 O_COL = O_NUM + 0x8;

[Setting category="General" name="IsEnabled"]
bool Setting_isEnabled = true;

[Setting category="General" name="Override color"]
bool Setting_colorOverride = false;

[Setting category="General" name="Color" color]
vec3 Setting_color(1.0f);

[Setting category="General" name="Hide text if interface is hidden"]
bool Setting_hideInterface = false;

[Setting category="Trigram" name="Text override"]
bool Setting_triOverride = false;

[Setting category="Trigram" name="Text"]
string Setting_triText = "ABC";

[Setting category="Trigram" name="Hide text"]
bool Setting_triHidden = false;

[Setting category="Number" name="Text override"]
bool Setting_numOverride = false;

[Setting category="Number" name="Text"]
string Setting_numText = "DE";

[Setting category="Number" name="Hide text"]
bool Setting_numHidden = false;

[Setting category="Opponents" name="Hide text"]
bool Setting_hideOpponents = false;

[Setting category="Opponents" name="Hide text if interface is hidden"]
bool Setting_hideOpponentsOnInterface = false;

Dev::HookInfo@ g_hook;
string         g_localDossardText;
TextVis        numberVis(2);
TextVis        trigramVis(3);

class TextVis {
    string text;
    private int m_length;
    bool hide;
    bool doOverride;

    TextVis(int length) {
        this.m_length = length;
    }

    void Update(uint64 textPtr) {
        if (this.hide || Setting_hideInterface && !UI::IsGameUIVisible()) {
            Dev::WriteCString(textPtr, Text::Repeat(" ", m_length));
        } else if (this.doOverride) {
            if (text.Length < m_length) {
                Dev::WriteCString(textPtr, text + Text::Repeat(" ", m_length - text.Length));
            } else if (text.Length > m_length) {
                Dev::WriteCString(textPtr, text.SubStr(0, m_length));
            } else {
                Dev::WriteCString(textPtr, text);
            }
        }
    }
}

void Main() {
    uint64 hookPtr = Dev::FindPattern("f3 0f 10 52 ?? 4c 8b da f3 0f 59 15 ?? ?? ?? ?? 4c 8b d1");
    if (hookPtr == 0x0) {
        error("Failed to find pattern");
        return;
    }
    @g_hook = Dev::Hook(hookPtr, 0x0, "UpdateDossard", Dev::PushRegisters::SSE);
    OnSettingsChanged();
    auto App = cast<CTrackMania>(GetApp());
    auto Network = cast<CTrackManiaNetwork>(App.Network);
    while (true) {
        yield();
        auto Playground = cast<CSmArenaClient>(App.CurrentPlayground);
        if (Playground is null or Playground.GameTerminals.Length == 0)
            continue;
        auto Player = cast<CSmPlayer>(Playground.GameTerminals[0].ControlledPlayer);
        if (Player is null)
            continue;
        auto ScriptPlayer = cast<CSmScriptPlayer>(Player.ScriptAPI);
        if (ScriptPlayer is null) {
            continue;
        }
        if (App.UserManagerScript.Users[0] is null)
            continue;
        auto trigram = App.UserManagerScript.Users[0].Config.User_Trigram;
        if (trigram == "") {
            trigram = App.MenuManager.MenuCustom_CurrentManiaApp.LocalUser.Trigram;
        }
        g_localDossardText = (!Network.IsMultiInternet || !Network.IsServer)
            ? trigram
            : ScriptPlayer.Dossard_Number + trigram
        ;
    }
}

void OnDestroyed() {
    if (g_hook !is null)
        Dev::Unhook(g_hook);
}

void OnSettingsChanged() {
    trigramVis.text = Setting_triText;
    trigramVis.hide = Setting_triHidden;
    trigramVis.doOverride = Setting_triOverride;
    numberVis.text = Setting_numText;
    numberVis.hide = Setting_numHidden;
    numberVis.doOverride = Setting_numOverride;
}

void UpdateDossard(uint64 rdx) {  // rdx = CSceneVehicleVisState
    auto App = cast<CTrackMania>(GetApp());
    if (!Setting_isEnabled || App.ActiveMenus.Length > 0 || App.CurrentPlayground is null)
        return;
    string playerDossard = (!App.Network.IsMultiInternet || !App.Network.IsServer)
        ? Dev::ReadCString(rdx + O_TRI, 3)
        : Dev::ReadCString(rdx + O_NUM, 5)
    ;
    if (g_localDossardText != playerDossard) {
        if (Setting_hideOpponents || (Setting_hideOpponentsOnInterface && !UI::IsGameUIVisible())) {
            Dev::WriteCString(rdx + O_NUM, "     ");
        }
        return;
    }
    trigramVis.Update(rdx + O_TRI);
    numberVis.Update(rdx + O_NUM);
    if (Setting_colorOverride) {
        Dev::Write(rdx + O_COL, uint8(Setting_color.x * 255.0f));
        Dev::Write(rdx + O_COL + 0x1, uint8(Setting_color.y * 255.0f));
        Dev::Write(rdx + O_COL + 0x2, uint8(Setting_color.z * 255.0f));
    }
}
