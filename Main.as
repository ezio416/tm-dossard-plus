[Setting name="Enabled"]bool sE=true;
[Setting name="Hide with game UI"]bool sH=false;
[Setting name="Override color"]bool sCO=false;
[Setting name="Color"color]vec3 sC(1);
[Setting name="Override trigram"]bool sTO=false;
[Setting name="Trigram text"]string sT="ABC";
[Setting name="Hide trigram"]bool sTH=false;
[Setting name="Override number"]bool sNO=false;
[Setting name="Number text"]string sN="DE";
[Setting name="Hide number"]bool sNH=false;
[Setting name="Hide on other cars"]bool sHO=false;
[Setting name="Hide on other cars with game UI"]bool sHOI=false;
uint16 O=Reflection::GetType("CSceneVehicleVisState").GetMember("GroundDist").Offset-12;
Dev::HookInfo@k;
string m;
void Main(){
    auto p=Dev::FindPattern("f3 0f 10 52 ?? 4c 8b da f3 0f 59 15 ?? ?? ?? ?? 4c 8b d1");
    if(p==0){error("bad");return;}
    @k=Dev::Hook(p,0,"H");
    auto a=cast<CTrackMania>(GetApp());
    while(true){
        yield();
        try {
            auto t=a.UserManagerScript.Users[0].Config.User_Trigram;
            if(t=="")t=a.MenuManager.MenuCustom_CurrentManiaApp.LocalUser.Trigram;
            m=(a.Network.IsMultiInternet?cast<CSmScriptPlayer>(cast<CSmPlayer>(
                a.CurrentPlayground.GameTerminals[0].ControlledPlayer).ScriptAPI).Dossard_Number:"")+t;
        } catch {}
    }
}
void OnDestroyed(){if(k!is null)Dev::Unhook(k);}
void H(uint64 rdx){rdx+=O;
    auto a=cast<CTrackMania>(GetApp());
    if(!sE||a.CurrentPlayground is null)return;
    if(m!=(a.Network.IsMultiInternet?Dev::ReadCString(rdx,5):Dev::ReadCString(rdx+2,3))){
        if(sHO||sHOI&&!UI::IsGameUIVisible())Dev::WriteCString(rdx,"     ");
        return;
    }
    W(rdx+2,3,sTH,sTO,sT);
    W(rdx,2,sNH,sNO,sN);
    if(sCO){
        Dev::Write(rdx+8,uint8(sC.x*255));
        Dev::Write(rdx+9,uint8(sC.y*255));
        Dev::Write(rdx+10,uint8(sC.z*255));
    }
}
void W(uint64 p,int l,bool h,bool c,string _){
    if(h||sH&&!UI::IsGameUIVisible())Dev::WriteCString(p,Text::Repeat(" ",l));
    else if(c)Dev::WriteCString(p,(_+Text::Repeat(" ",Math::Max(0,l-_.Length))).SubStr(0,l));
}
