const uint64 DOSSARD_OFFSET = Reflection::GetType("CSceneVehicleVisState").GetMember("GroundDist").Offset - 0xc;  // The numbers
const uint64 TRIGRAM_OFFSET = DOSSARD_OFFSET + 0x2;  // The letters
const uint64 COLOR_OFFSET   = DOSSARD_OFFSET + 0x8;
const string HOOK_PATTERN   = "f3 0f 10 52 ?? 4c 8b da f3 0f 59 15 ?? ?? ?? ?? 4c 8b d1";  // NSceneVehicleVis::ComputeSpeedKmhToDisplay

[Setting category="General" name="IsEnabled"]
bool Setting_isEnabled = true;

[Setting category="General" name="Override color"]
bool Setting_colorOverride = false;

[Setting category="General" name="Color" color]
vec3 Setting_color = vec3(1.0f);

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

Dev::HookInfo@ g_DossardHookInfo;
string         g_localDossardText;
TextVis        numberVis(2);
TextVis        trigramVis(3);

class TextVis {
    string text;
    private int m_length;
    bool hide;
    bool doOverride;

    TextVis(int length) {
        text = "";
        this.m_length = length;
    }

    void UpdateValues(const string&in text, bool hide, bool overrideText) {
        this.text = text;
        this.hide = hide;
        this.doOverride = overrideText;
    }

    void Update(uint64 textPtr) {
        if (this.hide || Setting_hideInterface && !UI::IsGameUIVisible()) {
            Dev::WriteCString(textPtr, RightPad("", m_length));
        } else if (this.doOverride) {
            if (text.Length < m_length) {
                Dev::WriteCString(textPtr, RightPad(text, m_length - text.Length));
            } else if (text.Length > m_length) {
                Dev::WriteCString(textPtr, text.SubStr(0, m_length));
            } else {
                Dev::WriteCString(textPtr, text);
            }
        }
    }
}

void Main() {
    uint64 hookPtr = Dev::FindPattern(HOOK_PATTERN);
    if (hookPtr == 0x0) {
        error("Failed to find pattern");
        return;
    }
    @g_DossardHookInfo = Dev::Hook(hookPtr, 0x0, "UpdateDossard", Dev::PushRegisters::SSE);
    OnSettingsChanged();
    auto app = cast<CTrackMania>(GetApp());
    auto network = cast<CTrackManiaNetwork>(app.Network);
    while (true) {
        yield();
        auto currentPlayground = cast<CSmArenaClient>(app.CurrentPlayground);
        if (currentPlayground is null or currentPlayground.GameTerminals.Length == 0)
            continue;
        auto csmPlayer = cast<CSmPlayer>(currentPlayground.GameTerminals[0].ControlledPlayer);
        if (csmPlayer is null)
            continue;
        auto scriptPlayer = cast<CSmScriptPlayer>(csmPlayer.ScriptAPI);
        if (scriptPlayer is null) {
            continue;
        }
        auto user = app.UserManagerScript.Users[0];
        if (user is null)
            continue;
        auto trigram = user.Config.User_Trigram;
        if (trigram == "") {
            trigram = app.MenuManager.MenuCustom_CurrentManiaApp.LocalUser.Trigram;
        }
        g_localDossardText = (!network.IsMultiInternet || !network.IsServer)
            ? trigram
            : scriptPlayer.Dossard_Number + trigram
        ;
    }
}

void OnDestroyed() {
    if (g_DossardHookInfo !is null)
        Dev::Unhook(g_DossardHookInfo);
}

void OnSettingsChanged() {
    trigramVis.UpdateValues(Setting_triText, Setting_triHidden, Setting_triOverride);
    numberVis.UpdateValues(Setting_numText, Setting_numHidden, Setting_numOverride);
}

string RightPad(const string&in text, int length) {
    string padding = "";
    for (int i = 0; i < length; i++) {
        padding += " ";
    }
    return text + padding;
}

void UpdateDossard(uint64 rdx) {  // rdx = CSceneVehicleVisState
    auto App = cast<CTrackMania>(GetApp());
    if (!Setting_isEnabled || App.ActiveMenus.Length > 0 || App.CurrentPlayground is null)
        return;
    string playerDossard = (!App.Network.IsMultiInternet || !App.Network.IsServer)
        ? Dev::ReadCString(rdx + TRIGRAM_OFFSET, 3)
        : Dev::ReadCString(rdx + DOSSARD_OFFSET, 5)
    ;
    if (g_localDossardText != playerDossard) {
        if (Setting_hideOpponents || (Setting_hideOpponentsOnInterface && !UI::IsGameUIVisible())) {
            Dev::WriteCString(rdx + DOSSARD_OFFSET, "     ");
        }
        return;
    }
    trigramVis.Update(rdx + TRIGRAM_OFFSET);
    numberVis.Update(rdx + DOSSARD_OFFSET);
    if (Setting_colorOverride) {
        Dev::Write(rdx + COLOR_OFFSET, uint8(Setting_color.x * 255.0f));
        Dev::Write(rdx + COLOR_OFFSET + 0x1, uint8(Setting_color.y * 255.0f));
        Dev::Write(rdx + COLOR_OFFSET + 0x2, uint8(Setting_color.z * 255.0f));
    }
}
