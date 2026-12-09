unit MasiObj;
{ Harness-only stub (never source): links the MASI assembler object MASIASM.OBJ so that
  tools/harness.py can place it at its oracle address 9:31E9.  The unit has no code of its
  own, so its code module is exactly the object.  Parameter lists are omitted: the declarations
  only bind the PUBLIC names of the object. }
{$G+,S-}
interface
procedure SetCodeAlias;
procedure DeltaDecode;
procedure DriverSetup;
procedure ShutdownDriver;
procedure GetDriverMode;
procedure GetDriverResult2;
procedure GetVersion;
procedure GetDriverInfo;
procedure GetDriverEntry;
procedure GetVoiceRec;
procedure StartPsm;
procedure StopSong;
procedure PauseSong;
procedure ResumeSong;
procedure UploadSample;
procedure PlaySample;
procedure StartVoice;
procedure StopVoice;
procedure SetVoiceVolume;
procedure SetVoicePan;
procedure VoiceActive;
procedure SetVoiceRate;
procedure OutputOn;
procedure OutputOff;
procedure PollMusic;
procedure SetMixer;
procedure SetTempo;
procedure InitCardHeap;
procedure LargestCardBlock;
procedure AllocCardMem;
procedure FreeCardMem;
procedure FreeCardTotal;
procedure SetMusicVolume;
procedure SetSfxVolume;
procedure StopAllVoices;
procedure GetDriverStatus;
implementation
{$L MASIASM.OBJ}
procedure SetCodeAlias; external;
procedure DeltaDecode; external;
procedure DriverSetup; external;
procedure ShutdownDriver; external;
procedure GetDriverMode; external;
procedure GetDriverResult2; external;
procedure GetVersion; external;
procedure GetDriverInfo; external;
procedure GetDriverEntry; external;
procedure GetVoiceRec; external;
procedure StartPsm; external;
procedure StopSong; external;
procedure PauseSong; external;
procedure ResumeSong; external;
procedure UploadSample; external;
procedure PlaySample; external;
procedure StartVoice; external;
procedure StopVoice; external;
procedure SetVoiceVolume; external;
procedure SetVoicePan; external;
procedure VoiceActive; external;
procedure SetVoiceRate; external;
procedure OutputOn; external;
procedure OutputOff; external;
procedure PollMusic; external;
procedure SetMixer; external;
procedure SetTempo; external;
procedure InitCardHeap; external;
procedure LargestCardBlock; external;
procedure AllocCardMem; external;
procedure FreeCardMem; external;
procedure FreeCardTotal; external;
procedure SetMusicVolume; external;
procedure SetSfxVolume; external;
procedure StopAllVoices; external;
procedure GetDriverStatus; external;
end.
