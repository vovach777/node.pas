program promise_chain_reject;
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{ A then_ handler returning Promise.reject; used to crash/hang on FPC (interface hard-cast). Expected: start, h1, h1 returned, caught x, end. }
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.core, np.promise, np.value;
procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  writeln('start');
  Promise.resolve(nil).then_(function(v: IValue): IValue begin writeln('h1'); result := Promise.reject(mkValue('x')); writeln('h1 returned') end)
                      .catch(function(v: IValue): IValue begin writeln('caught ', v.ToString); result := nil end);
  LoopHere;
  writeln('end');
end;

begin
  main;
end.
