program event_order2;
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{ Expected (same as Node.js 22): t1 n1 p1 t2 p2 p2b -- nextTick and promise jobs are drained after every timer callback. }
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.core, np.promise, np.value;
procedure log(const s: string); begin write(s, ' '); end;
procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  SetTimeout(procedure begin
    log('t1');
    Promise.resolve(nil).then_(procedure(v: IValue) begin log('p1') end);
    NextTick(procedure begin log('n1') end);
  end, 0);
  SetTimeout(procedure begin
    log('t2');
    Promise.resolve(nil).then_(function(v: IValue): IValue begin log('p2'); result := nil end)
                        .then_(procedure(v: IValue) begin log('p2b') end);
  end, 0);
  LoopHere;
  writeln;
end;

begin
  main;
end.
