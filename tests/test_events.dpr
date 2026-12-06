program test_events;
{ EventEmitter: on_/once/remove/emit, arguments, listeners added or removed
  during emit (regression for d1dfdc4, infinite loop). }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.eventEmitter, np.testing;

type
  PStr = ^string;   { FPC: PString is ^ShortString, not ^string }
const
  ev_a = 1; ev_b = 2; ev_c = 3; ev_d = 4;
var
  em: TEventEmitter;
  h: IEventHandler;
  n: integer;
  arg: string;
procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  em := TEventEmitter.Create;
  try
    { listeners run in subscription order }
    em.on_(ev_a, procedure begin log('a1') end);
    em.on_(ev_a, procedure begin log('a2') end);
    em.emit(ev_a);
    checkLog('a1 a2', 'listeners in subscription order');
    checkEq(em.CountOf(ev_a), 2, 'CountOf');

    { once fires one time }
    logClear;
    em.once(ev_b, procedure begin log('once') end);
    em.emit(ev_b); em.emit(ev_b);
    checkLog('once', 'once fires once');
    checkEq(em.CountOf(ev_b), 0, 'once removed after firing');

    { remove via handler }
    logClear;
    h := em.on_(ev_c, procedure begin log('removed?') end);
    h.remove;
    em.emit(ev_c);
    checkLog('', 'removed handler does not fire');

    { argument pointer }
    arg := 'hello';
    em.on_(ev_d, procedure(p: Pointer) begin checkEq(PStr(p)^, 'hello', 'event argument') end);
    em.emit(ev_d, @arg);

    { listener added during emit: not called in the same emit, no endless loop }
    logClear;
    n := 0;
    em.on_(ev_c, procedure
      begin
        inc(n);
        log('outer');
        if n < 100 then
          em.on_(ev_c, procedure begin log('inner') end);
      end);
    em.emit(ev_c);
    checkLog('outer', 'listener added during emit runs from the next emit');
    logClear;
    em.emit(ev_c);
    checkEq(n, 2, 'outer called again on 2nd emit');
    check(Pos('inner', logText) > 0, 'inner runs on the next emit');

    { listener removing itself during emit }
    logClear;
    h := em.on_(ev_b, procedure begin log('self-remove'); h.remove end);
    em.on_(ev_b, procedure begin log('next') end);
    em.emit(ev_b); em.emit(ev_b);
    checkLog('self-remove next next', 'self-removal during emit');

    { emit with no listeners is a no-op }
    em.emit(9999);
    check(true, 'emit without listeners');

    em.RemoveAll;
    check(em.isEmpty, 'RemoveAll empties the emitter');
  finally
    h := nil;
    em.Free;
  end;
  finishTests;
end;

begin
  main;
end.
