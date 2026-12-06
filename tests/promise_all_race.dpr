program allrace;
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{ Expected (same as Node.js 22): race: fast / all rejected: boom / all: ["a","b",42] }
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.core, np.promise, np.value;
function delayed(const s: string; ms: integer; fail: Boolean): IPromise;
begin
  result := Promise.new(procedure(ok, ko: TProc<IValue>)
    begin SetTimeout(procedure begin if fail then ko(mkValue(s)) else ok(mkValue(s)) end, ms) end);
end;
procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  Promise.all([delayed('a', 30, false), delayed('b', 10, false), 42])
    .then_(procedure(v: IValue) begin writeln('all: ', v.ToString) end);
  Promise.race([delayed('slow', 40, false), delayed('fast', 5, false)])
    .then_(procedure(v: IValue) begin writeln('race: ', v.ToString) end);
  Promise.all([delayed('x', 10, false), delayed('boom', 20, true)])
    .catch(function(v: IValue): IValue begin writeln('all rejected: ', v.ToString); result := nil end);
  LoopHere;
end;

begin
  main;
end.
