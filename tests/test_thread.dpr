program test_thread;
{ loop.newThread returns a promise: resolved with the thread's result on the
  loop thread, rejected with the thread's exception; the loop waits for the
  thread even when nobody subscribes; several threads run in parallel. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, Classes, np.common, np.libuv, np.value, np.promise, np.core, np.testing;

const
  N = 8;
var
  mainThread: uv_thread_t;
  sideEffect: integer;
  plist: array[0..N - 1] of IPromise;
  k: integer;

function slowSquare(x: integer): TFunc<IValue>;
begin
  result :=
    function: IValue
    begin
      sleep(50);
      result := TJSONNumber.Create(x * x);
    end;
end;

procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  startWatchdog(5000);
  mainThread := uv_thread_self;
  expectCalls('result delivered');
  expectCalls('exception delivered as rejection');
  expectCalls('all parallel results');

  { 1. result + which thread runs what }
  loop.newThread(
    function: IValue
    begin
      check(uv_thread_self <> mainThread, 'body runs in another thread');
      result := TJSONNumber.Create(42);
    end).then_(
    procedure(v: IValue)
    begin
      called('result delivered');
      check(uv_thread_self = mainThread, 'then_ runs on the loop thread');
      checkEq(v.ToString, '42', 'thread result');
    end);

  { 2. exception -> rejection, message kept }
  loop.newThread(
    function: IValue
    begin
      raise Exception.Create('boom in thread');
    end).catch(
    function(v: IValue): IValue
    begin
      called('exception delivered as rejection');
      check(v is TExceptionValue, 'rejection value is TExceptionValue');
      if v is TExceptionValue then
        checkEq((v as TExceptionValue).value.Message, 'boom in thread', 'exception message');
      result := nil;
    end);

  { 3. nobody subscribes: the loop must still wait for the thread (no hang, no early exit) }
  sideEffect := 0;
  loop.newThread(
    function: IValue
    begin
      sleep(100);
      sideEffect := 1;
    end);

  { 4. N threads in parallel: total time ~ one sleep, not N }
  for k := 0 to N - 1 do
    plist[k] := loop.newThread(slowSquare(k));
  Promise.all([plist[0], plist[1], plist[2], plist[3], plist[4], plist[5], plist[6], plist[7]]).then_(
    procedure(v: IValue)
    begin
      called('all parallel results');
      checkEq(v.ToString, '[0,1,4,9,16,25,36,49]', 'Promise.all of thread results');
    end);

  LoopHere;
  checkEq(sideEffect, 1, 'loop waited for the unsubscribed thread');
  finishTests;
end;

begin
  main;
end.
