program cross_thread_post;
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{ Expected: all three callbacks posted from the worker run on the main loop. Note: loop is a threadvar -- inside a worker, plain NextTick/SetImmediate would create the worker's own loop, so capture the main loop. }
uses {$IFDEF UNIX}cthreads,{$ENDIF} SysUtils, np.core;
var main: TLoop;
begin
  main := loop;
  main.newThread(
    procedure begin
      main.NextTick(procedure begin writeln('main.NextTick from worker -> ran on loop') end);
      main.queueMicrotask(procedure begin writeln('main.queueMicrotask from worker -> ran on loop') end);
      main.setImmediate(procedure begin writeln('main.setImmediate from worker -> ran on loop') end);
    end,
    procedure begin writeln('worker joined') end);
  LoopHere;
  writeln('loop exited');
end.
