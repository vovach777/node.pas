program event_order1;
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{ Expected (same as Node.js 22): 1 sync / 2 nextTick / 3 promise.then / 4 nextTick from inside then / then setTimeout 0 and setImmediate (their order is not fixed in Node either). }
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.core, np.promise, np.value;

procedure log(const s: string);
begin
  writeln(s);
end;

procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  SetTimeout(procedure begin log('5 setTimeout 0') end, 0);
  SetImmediate(procedure begin log('6 setImmediate') end);
  Promise.resolve(nil).then_(
     procedure(v: IValue)
     begin
       log('3 promise.then');
       NextTick(procedure begin log('4 nextTick from inside then') end);
     end);
  NextTick(procedure begin log('2 nextTick') end);
  log('1 sync');
  LoopHere;
end;

begin
  main;
end.
