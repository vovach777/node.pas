program unhandled_rejection;
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{ Run with an argument. Expected:
    (none)  -> stderr "Unhandled promise rejection: A: ...", loop stops, exit code 1
    chain   -> stderr "Unhandled promise rejection: from chain", exit code 1
    handled -> "C caught", "D caught in setTimeout 0", "timer 50ms still runs", exit code 0 }
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.core, np.promise, np.value;
var mode: string; p3: IPromise;
procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  mode := ParamStr(1);
  if mode = 'handled' then begin
    Promise.new(procedure(ok, ko: TProc<IValue>) begin ko(mkValue('C')) end)
           .catch(function(v: IValue): IValue begin writeln('C caught'); result := nil end);
    p3 := Promise.new(procedure(ok, ko: TProc<IValue>) begin ko(mkValue('D')) end);
    SetTimeout(procedure begin p3.catch(function(v: IValue): IValue begin writeln('D caught in setTimeout 0'); result := nil end); p3 := nil end, 0);
    SetTimeout(procedure begin writeln('timer 50ms still runs') end, 50);
  end else if mode = 'chain' then begin
    { rejection travels down a chain without onRejected and nobody catches it at the end }
    Promise.resolve(nil).then_(function(v: IValue): IValue begin result := Promise.reject(mkValue('from chain')) end)
                        .then_(function(v: IValue): IValue begin writeln('MUST NOT RUN'); result := nil end);
    SetTimeout(procedure begin writeln('MUST NOT RUN: loop must stop') end, 50);
  end else begin
    Promise.new(procedure(ok, ko: TProc<IValue>) begin ko(mkValue('A: new+ko, no handler')) end);
    SetTimeout(procedure begin writeln('MUST NOT RUN: loop must stop') end, 50);
  end;
  LoopHere;
  writeln('after LoopHere, exit code ', ExitCode);
end;

begin
  main;
end.
