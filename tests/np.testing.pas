unit np.testing;

{ Minimal test harness for node.pas test programs (Delphi and FPC).

  - check / checkEq: immediate assertions; a failure prints "[FAIL] name ...".
  - log(s) collects an event trace; checkLog(expected) compares the trace.
  - expectCalls(name, n) + called(name): asynchronous steps that must run
    exactly n times before finishTests.
  - startWatchdog(ms): fails the program if the loop is still running after ms.
  - finishTests: prints the summary and sets ExitCode (0 = all passed). }

interface

uses SysUtils, Classes, np.common;

procedure check(cond: Boolean; const name: string);
procedure checkEq(const got, expected: string; const name: string); overload;
procedure checkEq(got, expected: Int64; const name: string); overload;

procedure log(const s: string);
function  logText: string;
procedure logClear;
procedure checkLog(const expected: string; const name: string);

procedure expectCalls(const name: string; count: integer = 1);
procedure called(const name: string);

procedure startWatchdog(ms: integer = 5000);
function  finishTests: integer;

implementation

uses np.core;

var
  passed, failed: integer;
  trace: TStringList;
  expNames: TStringList;   { Objects[] holds the expected count }
  gotNames: TStringList;   { Objects[] holds the actual count }
  watchdog: INPTimer;

procedure check(cond: Boolean; const name: string);
begin
  if cond then
    inc(passed)
  else
  begin
    inc(failed);
    WriteLn('[FAIL] ', name);
  end;
end;

procedure checkEq(const got, expected: string; const name: string);
begin
  if got = expected then
    inc(passed)
  else
  begin
    inc(failed);
    WriteLn('[FAIL] ', name);
    WriteLn('       expected: ', expected);
    WriteLn('       got     : ', got);
  end;
end;

procedure checkEq(got, expected: Int64; const name: string);
begin
  checkEq(IntToStr(got), IntToStr(expected), name);
end;

procedure log(const s: string);
begin
  trace.Add(s);
end;

function logText: string;
var
  i: integer;
begin
  result := '';
  for i := 0 to trace.Count - 1 do
  begin
    if i > 0 then
      result := result + ' ';
    result := result + trace[i];
  end;
end;

procedure logClear;
begin
  trace.Clear;
end;

procedure checkLog(const expected: string; const name: string);
begin
  checkEq(logText, expected, name);
end;

procedure expectCalls(const name: string; count: integer);
begin
  expNames.AddObject(name, TObject(PtrInt(count)));
end;

procedure called(const name: string);
var
  i: integer;
begin
  i := gotNames.IndexOf(name);
  if i < 0 then
    gotNames.AddObject(name, TObject(PtrInt(1)))
  else
    gotNames.Objects[i] := TObject(PtrInt(gotNames.Objects[i]) + 1);
end;

procedure startWatchdog(ms: integer);
begin
  watchdog := SetTimeout(
    procedure
    begin
      inc(failed);
      WriteLn('[FAIL] watchdog: loop still running after ', ms, ' ms');
      loop.terminate;
    end, ms);
  watchdog.unref;   { must not keep the loop alive by itself }
end;

function finishTests: integer;
var
  i, j, want, got: integer;
begin
  for i := 0 to expNames.Count - 1 do
  begin
    want := integer(PtrInt(expNames.Objects[i]));
    j := gotNames.IndexOf(expNames[i]);
    if j < 0 then got := 0 else got := integer(PtrInt(gotNames.Objects[j]));
    checkEq(got, want, 'calls of "' + expNames[i] + '"');
  end;
  for i := 0 to gotNames.Count - 1 do
    if expNames.IndexOf(gotNames[i]) < 0 then
      check(false, 'unexpected call "' + gotNames[i] + '"');
  if assigned(watchdog) then
  begin
    watchdog.Clear;
    watchdog := nil;
  end;
  WriteLn(Format('%s: %d passed, %d failed',
    [ExtractFileName(ParamStr(0)), passed, failed]));
  if failed > 0 then
    ExitCode := 1;
  result := failed;
end;

initialization
  trace := TStringList.Create;
  expNames := TStringList.Create;
  gotNames := TStringList.Create;
finalization
  trace.Free;
  expNames.Free;
  gotNames.Free;
end.
