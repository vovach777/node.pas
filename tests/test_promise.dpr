program test_promise;
{ Promise semantics: values through chains, errors, adoption, all/race, done. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.core, np.promise, np.value, np.testing;

function delayed(const v: IValue; ms: integer; fail: Boolean = false): IPromise;
begin
  result := Promise.new(procedure(ok, ko: TProc<IValue>)
    begin
      SetTimeout(procedure begin if fail then ko(v) else ok(v) end, ms);
    end);
end;

function str(const v: IValue): string;
begin
  if v = nil then result := 'nil' else result := v.ToString;
end;

procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  startWatchdog(5000);

  { 1. value flows and is transformed through a chain }
  expectCalls('chain');
  Promise.resolve(mkValue(1))
    .then_(function(v: IValue): IValue begin result := mkValue(v.ToString + '2') end)
    .then_(function(v: IValue): IValue begin result := mkValue(v.ToString + '3') end)
    .then_(procedure(v: IValue) begin called('chain'); checkEq(str(v), '123', 'chain value') end);

  { 2. then_ is always asynchronous, even on a resolved promise }
  log('before');
  Promise.resolve(nil).then_(procedure(v: IValue) begin log('then') end);
  log('after');

  { 3. exception in a handler rejects; catch recovers; chain continues }
  expectCalls('recovered');
  Promise.resolve(nil)
    .then_(function(v: IValue): IValue begin raise Exception.Create('oops') end)
    .then_(function(v: IValue): IValue begin called('MUST NOT RUN after exception'); result := nil end)
    .catch(function(e: IValue): IValue begin check(Pos('oops', str(e)) > 0, 'catch gets the exception text'); result := mkValue('ok') end)
    .then_(procedure(v: IValue) begin called('recovered'); checkEq(str(v), 'ok', 'value after catch') end);

  { 4. exception in the executor rejects }
  expectCalls('executor raise');
  Promise.new(procedure(ok, ko: TProc<IValue>) begin raise Exception.Create('in executor') end)
    .catch(function(e: IValue): IValue begin called('executor raise'); check(Pos('in executor', str(e)) > 0, 'executor exception text'); result := nil end);

  { 5. resolve/reject only once }
  expectCalls('once');
  Promise.new(procedure(ok, ko: TProc<IValue>)
    begin ok(mkValue('first')); ok(mkValue('second')); ko(mkValue('third')) end)
    .then_(procedure(v: IValue) begin called('once'); checkEq(str(v), 'first', 'first resolution wins') end,
           procedure(v: IValue) begin called('MUST NOT RUN: rejected after resolve') end);

  { 6. a handler returning a promise: the chain waits for it (adoption) }
  expectCalls('adopt resolved');
  Promise.resolve(nil)
    .then_(function(v: IValue): IValue begin result := delayed(mkValue('late'), 20) end)
    .then_(procedure(v: IValue) begin called('adopt resolved'); checkEq(str(v), 'late', 'adopted value') end);
  expectCalls('adopt rejected');
  Promise.resolve(nil)
    .then_(function(v: IValue): IValue begin result := Promise.reject(mkValue('no')) end)
    .catch(function(e: IValue): IValue begin called('adopt rejected'); checkEq(str(e), 'no', 'adopted rejection'); result := nil end);

  { 7. rejection skips then_ without onRejected }
  expectCalls('skip');
  delayed(mkValue('err'), 5, true)
    .then_(function(v: IValue): IValue begin called('MUST NOT RUN: then on rejected'); result := nil end)
    .then_(function(v: IValue): IValue begin called('MUST NOT RUN: then on rejected 2'); result := nil end)
    .catch(function(e: IValue): IValue begin called('skip'); checkEq(str(e), 'err', 'rejection passes through'); result := nil end);

  { 8. Promise.all: order of results = order of inputs; plain values allowed }
  expectCalls('all');
  Promise.all([delayed(mkValue('a'), 30), delayed(mkValue('b'), 10), 42])
    .then_(procedure(v: IValue) begin called('all'); checkEq(str(v), '["a","b",42]', 'all result order') end);
  expectCalls('all empty');
  Promise.all([])
    .then_(procedure(v: IValue) begin called('all empty'); checkEq(str(v), '[]', 'all of nothing') end);
  expectCalls('all rejects');
  Promise.all([delayed(mkValue('x'), 10), delayed(mkValue('boom'), 5, true)])
    .catch(function(e: IValue): IValue begin called('all rejects'); checkEq(str(e), 'boom', 'all rejects with first error'); result := nil end);

  { 9. Promise.race: first settled wins }
  expectCalls('race');
  Promise.race([delayed(mkValue('slow'), 40), delayed(mkValue('fast'), 5)])
    .then_(procedure(v: IValue) begin called('race'); checkEq(str(v), 'fast', 'race winner') end);
  expectCalls('race reject');
  Promise.race([delayed(mkValue('slow'), 40), delayed(mkValue('fail'), 5, true)])
    .catch(function(e: IValue): IValue begin called('race reject'); checkEq(str(e), 'fail', 'race rejects'); result := nil end);

  { 10. done runs on both outcomes }
  expectCalls('done', 2);
  delayed(mkValue(1), 5).done(procedure begin called('done') end);
  delayed(mkValue(1), 5, true).catch(function(e: IValue): IValue begin result := nil end).done(procedure begin called('done') end);

  LoopHere;
  checkLog('before after then', 'then_ is asynchronous');
  finishTests;
end;

begin
  main;
end.
