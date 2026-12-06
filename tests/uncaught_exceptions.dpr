program uncaught_exceptions;
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{ Expected: three "Uncaught exception: ..." lines on stderr, the loop keeps going, a throwing then() rejects its promise, "done". }
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.core, np.promise, np.value;
procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  NextTick(procedure begin raise Exception.Create('boom in nextTick') end);
  queueMicrotask(procedure begin raise Exception.Create('boom in microtask') end);
  SetImmediate(procedure begin raise Exception.Create('boom in setImmediate') end);
  NextTick(procedure begin writeln('loop keeps going') end);
  Promise.resolve(nil).then_(function(v: IValue): IValue begin raise Exception.Create('boom in then') end)
                      .catch(function(v: IValue): IValue begin writeln('then-exception -> rejected promise, caught'); result := nil end);
  LoopHere;
  writeln('done');
end;

begin
  main;
end.
