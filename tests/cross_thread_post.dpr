program cross_thread_post;
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{ Expected: all three callbacks posted from the worker run on the main loop. Note: loop is a threadvar -- inside a worker, plain NextTick/SetImmediate would create the worker's own loop, so capture the main loop. }
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.value, np.promise, np.core;
var mainLoop: TLoop;
procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  mainLoop := loop;
  mainLoop.newThread(
    function: IValue begin
      mainLoop.NextTick(procedure begin writeln('main.NextTick from worker -> ran on loop') end);
      mainLoop.queueMicrotask(procedure begin writeln('main.queueMicrotask from worker -> ran on loop') end);
      mainLoop.setImmediate(procedure begin writeln('main.setImmediate from worker -> ran on loop') end);
    end).then_(
    procedure(v: IValue) begin writeln('worker joined') end);
  LoopHere;
  writeln('loop exited');
end;

begin
  main;
end.
