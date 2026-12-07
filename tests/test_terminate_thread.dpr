program test_terminate_thread;
{ loop.terminate while newThread threads still run: other handles are
  closed at once, but the loop object stays alive until the threads have
  posted their joins (no use-after-free), then LoopHere returns.
  A worker waiting in L.waitTerminate wakes at terminate. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.value, np.promise, np.core, np.testing;

var
  L: TLoop;
  t0: TDateTime;
  waiterStopped: integer;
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
  expectCalls('waiter joined');
  L := loop;   { captured here: inside the worker 'loop' would be its own }
  waiterStopped := 0;
  t0 := Now;

  check(not L.waitTerminate(0), 'waitTerminate(0) is false before terminate');
  { a worker that would run "forever": it only stops when asked }
  L.newThread(
    function: IValue
    begin
      while not L.waitTerminate(10000) do
        ;
      waiterStopped := 1;
    end).then_(procedure(v: IValue) begin called('waiter joined') end);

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
  checkEq(waiterStopped, 1, 'waitTerminate woke the waiter');
  check((Now - t0) * 86400 < 2, 'the waiter woke at terminate, not after its 10 s timeout');
  { a timer due in the same timers phase may still fire (uv_stop ends the
    loop after the current phase); without the close it would be ~40 }
  check(ticksAfterTerminate <= 1, 'other handles stopped at terminate (ticks after: ' + IntToStr(ticksAfterTerminate) + ')');
  finishTests;
end;

begin
  main;
end.
