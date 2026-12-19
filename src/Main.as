DossardVis@ g_playerDossard;
string g_localDossardText;

void Main() {
    SetupDossard();
    SetupHook();
    startnew(PlayerDossardValidation);
}

void SetupDossard() {
    @g_playerDossard = DossardVis();
    g_playerDossard.UpdateSettings();
}

void OnSettingsChanged() {
    g_playerDossard.UpdateSettings();
}

void UpdateDossard(uint64 rdx) {
    if (!Setting_isEnabled || IsNotPlaying())
        return;

    bool isOpponentDossard = !IsPlayerDossard(rdx);

    if (isOpponentDossard) {
        UpdateOpponent(rdx); // rdx = CSceneVehicleVisState
        return;
    }

    g_playerDossard.Update(rdx);
}

void PlayerDossardValidation() {
    while (true) {
        auto scriptPlayer = GetScriptPlayer();

        if (scriptPlayer is null) {
            yield();
        }

        g_localDossardText = IsSinglePlayer()
            ? GetUserTrigram()
            : scriptPlayer.Dossard_Number + GetUserTrigram()
        ;

        sleep(3);
    }
}

class ColorVis {
    private vec3 m_color;
    bool doOverride;

    ColorVis() {
        m_color = vec3(255, 255, 255);
    }

    vec3 color {
        get const {
            return m_color;
        }

        set {
            m_color.x = ToRGBFloat(value.x);
            m_color.y = ToRGBFloat(value.y);
            m_color.z = ToRGBFloat(value.z);
        }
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
    }

    void UpdateSettings() {
        trigramVis.UpdateValues(Setting_triText, Setting_triHidden, Setting_triOverride);
        numberVis.UpdateValues(Setting_numText, Setting_numHidden, Setting_numOverride);
        colorVis.color = Setting_color;
        colorVis.doOverride = Setting_colorOverride;
    }

    void Update(uint64 rdx) {
        trigramVis.Update(rdx + Constants::TRIGRAM_OFFSET);
        numberVis.Update(rdx + Constants::DOSSARD_OFFSET);
        colorVis.Update(rdx + Constants::COLOR_OFFSET);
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

    void UpdateValues(const string &in text, bool hide, bool overrideText) {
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
            Dev::WriteCString(textPtr, EmptyStr(m_length));
            return;
        }

        if (this.doOverride) {
            Dev::WriteCString(textPtr, GetText());
            return;
        }
    }
}

float ToRGBFloat(const float&in value) {
    return value * 255.0;
}

bool isInterfaceHidden() {
    return Setting_hideInterface && !UI::IsGameUIVisible();
}

bool IsSinglePlayer() {
    auto network = cast<CTrackManiaNetwork>(GetApp().Network);
    return !network.IsMultiInternet || !network.IsServer;
}

bool IsNotPlaying() {
    auto app = GetApp();
    bool isInMenu = app.ActiveMenus.Length > 0;
    bool noCurrentPlayground = app.CurrentPlayground is null;
    return isInMenu || noCurrentPlayground;
}

CSmScriptPlayer@ GetScriptPlayer() {
    auto app = cast<CTrackMania>(GetApp());
    auto currentPlayground = cast<CSmArenaClient>(app.CurrentPlayground);

    if (currentPlayground is null || currentPlayground.GameTerminals.Length <= 0)
        return null;

    auto csmPlayer = cast<CSmPlayer>(currentPlayground.GameTerminals[0].ControlledPlayer);

    if (csmPlayer is null)
        return null;

    return cast<CSmScriptPlayer>(csmPlayer.ScriptAPI);
}

bool IsPlayerDossard(uint64 ptr) {
    string playerDossard = IsSinglePlayer()
        ? Dev::ReadCString(ptr + Constants::TRIGRAM_OFFSET, 3)
        : Dev::ReadCString(ptr + Constants::DOSSARD_OFFSET, 5)
    ;
    return g_localDossardText == playerDossard;
}

string GetTrigramFromMenuManager() {
    auto app = cast<CTrackMania>(GetApp());
    auto menuManager = cast<CTrackManiaMenus>(app.MenuManager);
    auto localUser = cast<CTrackManiaPlayerInfo>(menuManager.MenuCustom_CurrentManiaApp.LocalUser);
    return localUser.Trigram;
}

string GetUserTrigram() {
    auto app = cast<CTrackMania>(GetApp());
    auto userManagerScript = app.UserManagerScript;
    auto user = userManagerScript.Users[0];

    if (user is null)
        return "";
    auto trigram = user.Config.User_Trigram;

    if (trigram == "") {
        trigram = GetTrigramFromMenuManager();
    }

    return trigram;
}

string RightPad(const string&in text, int length) {
    string padding = "";
    for (int i = 0; i < length; i++) {
        padding += " ";
    }
    return text + padding;
}

string EmptyStr(int length) {
    return RightPad("", length);
}

namespace Constants {
    const uint64 DOSSARD_OFFSET = Reflection::GetType("CSceneVehicleVisState").GetMember("GroundDist").Offset - 0xc;  // The numbers
    const uint64 TRIGRAM_OFFSET = DOSSARD_OFFSET + 0x2;  // The letters
    const uint64 COLOR_OFFSET = DOSSARD_OFFSET + 0x8;
    const string HOOK_PATTERN = "f3 0f 10 52 ?? 4c 8b da f3 0f 59 15 ?? ?? ?? ?? 4c 8b d1";
}

Dev::HookInfo@ g_DossardHookInfo;

// This is temporary solution until dependency plugin is done
// So I recommend waiting if you plan on reusing this code for something else.

void SetupHook() {
    // This hooks NSceneVehicleVis::ComputeSpeedKmhToDisplay
    uint64 hookPtr = Dev::FindPattern(Constants::HOOK_PATTERN);

    if (hookPtr == 0) {
        error("Failed to find pattern");
        return;
    }

    @g_DossardHookInfo = Dev::Hook(hookPtr, 0, "UpdateDossard", Dev::PushRegisters::SSE);
}

void OnDestroyed() {
    if (g_DossardHookInfo is null)
        return;
    Dev::Unhook(g_DossardHookInfo);
}

void UpdateOpponent(uint64 rdx) {
    bool hideOpponentInterface = Setting_hideOpponentsOnInterface && !UI::IsGameUIVisible();
    bool hideOpponentText = Setting_hideOpponents || hideOpponentInterface;

    if (hideOpponentText) {
        Dev::WriteCString(rdx + Constants::DOSSARD_OFFSET, EmptyStr(5));
    }
    return;
}

[Setting category="General" name="IsEnabled"]
bool Setting_isEnabled = true;

[Setting category="General" name="Override color"]
bool Setting_colorOverride = false;

[Setting color category="General" name="Color"]
vec3 Setting_color = vec3(1.0, 1.0, 1.0);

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
