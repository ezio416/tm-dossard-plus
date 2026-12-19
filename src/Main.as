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
DossardVis     g_playerDossard;

class ColorVis {
    vec3 color;
    bool doOverride;

    ColorVis() {
        color = vec3(255.0f);
    }

    void Update(uint64 colorPtr) {
        if (!this.doOverride) {
            return;
        }
        Dev::Write(colorPtr, uint8(color.x));
        Dev::Write(colorPtr + 0x1, uint8(color.y));
        Dev::Write(colorPtr + 0x2, uint8(color.z));
    }
}

class DossardVis {
    TextVis@ trigramVis;
    TextVis@ numberVis;
    ColorVis@ colorVis;

    DossardVis() {
        @trigramVis = TextVis(3);
        @numberVis = TextVis(2);
        @colorVis = ColorVis();

        UpdateSettings();
    }

    void UpdateSettings() {
        trigramVis.UpdateValues(Setting_triText, Setting_triHidden, Setting_triOverride);
        numberVis.UpdateValues(Setting_numText, Setting_numHidden, Setting_numOverride);
        colorVis.color = Setting_color * 255.0f;
        colorVis.doOverride = Setting_colorOverride;
    }

    void Update(uint64 rdx) {
        trigramVis.Update(rdx + TRIGRAM_OFFSET);
        numberVis.Update(rdx + DOSSARD_OFFSET);
        colorVis.Update(rdx + COLOR_OFFSET);
    }
}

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

    string GetText() {
        if (text.Length < m_length) {
            return RightPad(text, m_length - text.Length);
        }
        if (text.Length > m_length) {
            return text.SubStr(0, m_length);
        }
        return text;
    }

    void Update(uint64 textPtr) {
        bool hideText = this.hide || Setting_hideInterface && !UI::IsGameUIVisible();
        if (hideText) {
            Dev::WriteCString(textPtr, RightPad("", m_length));
            return;
        }
        if (this.doOverride) {
            Dev::WriteCString(textPtr, GetText());
        }
    }
}

void Main() {
    uint64 hookPtr = Dev::FindPattern(HOOK_PATTERN);
    if (hookPtr == 0) {
        error("Failed to find pattern");
        return;
    }
    @g_DossardHookInfo = Dev::Hook(hookPtr, 0, "UpdateDossard", Dev::PushRegisters::SSE);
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
    g_playerDossard.UpdateSettings();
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
    auto network = cast<CTrackManiaNetwork>(GetApp().Network);
    string playerDossard = (!network.IsMultiInternet || !network.IsServer)
        ? Dev::ReadCString(rdx + TRIGRAM_OFFSET, 3)
        : Dev::ReadCString(rdx + DOSSARD_OFFSET, 5)
    ;
    if (g_localDossardText != playerDossard) {
        if (Setting_hideOpponents || (Setting_hideOpponentsOnInterface && !UI::IsGameUIVisible())) {
            Dev::WriteCString(rdx + DOSSARD_OFFSET, "     ");
        }
        return;
    }
    g_playerDossard.Update(rdx);
}
