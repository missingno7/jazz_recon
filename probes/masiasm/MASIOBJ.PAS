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
procedure DrvFn01;
procedure GetDriverMode;
procedure GetDriverResult2;
procedure GetVersion;
procedure GetDriverInfo;
procedure GetDriverEntry;
procedure GetVoiceRec;
procedure StartPsm;
procedure DrvFn08;
procedure DrvFn09;
procedure DrvFn10;
procedure DrvFn18;
procedure DrvFn12;
procedure DrvFn13;
procedure DrvFn15;
procedure DrvFn16;
procedure DrvFn17;
procedure DrvFn19;
procedure DrvFn20;
procedure DrvFn02;
procedure DrvFn03;
procedure DrvFn04;
procedure DrvFn05;
procedure DrvFn06;
procedure DrvFn21;
procedure DrvFn22;
procedure DrvFn23;
procedure DrvFn24;
procedure DrvFn25;
procedure DrvFn26;
procedure DrvFn27;
procedure DrvFn28;
procedure GetDriverStatus;
implementation
{$L MASIASM.OBJ}
procedure SetCodeAlias; external;
procedure DeltaDecode; external;
procedure DriverSetup; external;
procedure DrvFn01; external;
procedure GetDriverMode; external;
procedure GetDriverResult2; external;
procedure GetVersion; external;
procedure GetDriverInfo; external;
procedure GetDriverEntry; external;
procedure GetVoiceRec; external;
procedure StartPsm; external;
procedure DrvFn08; external;
procedure DrvFn09; external;
procedure DrvFn10; external;
procedure DrvFn18; external;
procedure DrvFn12; external;
procedure DrvFn13; external;
procedure DrvFn15; external;
procedure DrvFn16; external;
procedure DrvFn17; external;
procedure DrvFn19; external;
procedure DrvFn20; external;
procedure DrvFn02; external;
procedure DrvFn03; external;
procedure DrvFn04; external;
procedure DrvFn05; external;
procedure DrvFn06; external;
procedure DrvFn21; external;
procedure DrvFn22; external;
procedure DrvFn23; external;
procedure DrvFn24; external;
procedure DrvFn25; external;
procedure DrvFn26; external;
procedure DrvFn27; external;
procedure DrvFn28; external;
procedure GetDriverStatus; external;
end.
