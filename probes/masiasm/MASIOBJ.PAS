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
procedure DrvFn09;
procedure DrvFn10;
procedure UploadSample;
procedure PlaySample;
procedure DrvFn13;
procedure StopVoice;
procedure DrvFn16;
procedure SetVoicePan;
procedure DrvFn19;
procedure DrvFn20;
procedure DrvFn02;
procedure DrvFn03;
procedure PollMusic;
procedure DrvFn05;
procedure SetTempo;
procedure DrvFn21;
procedure DrvFn22;
procedure AllocCardMem;
procedure FreeCardMem;
procedure DrvFn25;
procedure SetMusicVolume;
procedure SetSfxVolume;
procedure DrvFn28;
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
procedure DrvFn09; external;
procedure DrvFn10; external;
procedure UploadSample; external;
procedure PlaySample; external;
procedure DrvFn13; external;
procedure StopVoice; external;
procedure DrvFn16; external;
procedure SetVoicePan; external;
procedure DrvFn19; external;
procedure DrvFn20; external;
procedure DrvFn02; external;
procedure DrvFn03; external;
procedure PollMusic; external;
procedure DrvFn05; external;
procedure SetTempo; external;
procedure DrvFn21; external;
procedure DrvFn22; external;
procedure AllocCardMem; external;
procedure FreeCardMem; external;
procedure DrvFn25; external;
procedure SetMusicVolume; external;
procedure SetSfxVolume; external;
procedure DrvFn28; external;
procedure GetDriverStatus; external;
end.
