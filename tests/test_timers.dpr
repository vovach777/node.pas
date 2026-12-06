program test_timers;
{ Timers, setImmediate, nextTick, queueMicrotask: order and cancellation. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.core, np.testing;

var
  interval, cancelled: INPTimer;
  ticks: integer;
  t0: uint64;
procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  startWatchdog(5000);
  t0 := loop.now;

  { timers fire in order of their delay, not of creation }
  SetTimeout(procedure begin log('t30') end, 30);
  SetTimeout(procedure begin log('t10') end, 10);
  SetTimeout(procedure begin log('t20') end, 20);
  { equal delay: creation order }
  SetTimeout(procedure begin log('e1') end, 40);
  SetTimeout(procedure begin log('e2') end, 40);

  { a cleared timer never fires }
  cancelled := SetTimeout(procedure begin called('cancelled timer') end, 15);
  cancelled.Clear;
  cancelled := nil;

  { interval: fires until cleared from its own callback }
  expectCalls('interval', 3);
  ticks := 0;
  interval := SetInterval(
    procedure
    begin
      called('interval');
      inc(ticks);
      if ticks = 3 then
      begin
        interval.Clear;
        interval := nil;
      end;
    end, 5);

  { a timer scheduled from inside a timer }
  expectCalls('nested timer');
  SetTimeout(procedure
    begin
      SetTimeout(procedure begin called('nested timer') end, 5);
    end, 5);

  { delay is respected (loop clock, ms) }
  expectCalls('delay 50');
  SetTimeout(procedure
    begin
      called('delay 50');
      check(loop.now - t0 >= 50, 'setTimeout 50 fired after >= 50 ms');
    end, 50);

  LoopHere;
  checkLog('t10 t20 t30 e1 e2', 'timers fire in delay order, equal delays in creation order');

  { second loop pass in the same thread: queues work again after LoopHere }
  logClear;
  SetImmediate(procedure begin log('immediate') end);
  queueMicrotask(procedure begin log('micro') end);
  NextTick(procedure begin log('tick') end);
  log('sync');
  LoopHere;
  checkLog('sync tick micro immediate', 'sync < nextTick < microtask < setImmediate');

  finishTests;
end;

begin
  main;
end.
