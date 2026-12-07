program test_terminate_thread;
{ loop.terminate while a newThread thread still runs: other handles are
  closed at once, but the loop object stays alive until the thread has
  posted its join (no use-after-free), then LoopHere returns. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.value, np.promise, np.core, np.testing;

var
  threadDone: integer;
  ticksAfterTerminate: integer;
  terminated: Boolean;

procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  threadDone := 0;
  ticksAfterTerminate := 0;
  terminated := false;
  expectCalls('thread joined after terminate');

  loop.newThread(
    function: IValue
    begin
      sleep(200);
      threadDone := 1;
    end).then_(
    procedure(v: IValue)
    begin
      called('thread joined after terminate');
    end);

  { an interval that would keep the loop alive forever: terminate must close it }
  SetInterval(
    procedure
    begin
      if terminated then
        inc(ticksAfterTerminate);
    end, 5);

  SetTimeout(
    procedure
    begin
      terminated := true;
      loop.terminate;
    end, 20);

  LoopHere;
  checkEq(threadDone, 1, 'LoopHere returned only after the thread finished');
  { a timer due in the same timers phase may still fire (uv_stop ends the
    loop after the current phase); without the close it would be ~40 }
  check(ticksAfterTerminate <= 1, 'other handles stopped at terminate (ticks after: ' + IntToStr(ticksAfterTerminate) + ')');
  finishTests;
end;

begin
  main;
end.
