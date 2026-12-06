program test_value;
{ np.value: TAnyArray / TAnyObject operations and JSON round trip. }
{$IFDEF FPC}{$mode delphiunicode}{$modeswitch functionreferences}{$modeswitch anonymousfunctions}{$ENDIF}
{$APPTYPE CONSOLE}
uses {$IFDEF UNIX}cthreads, cwstring,{$ENDIF} SysUtils, np.common, np.value, np.testing;

var
  ref, back: IValue;
  a: TAnyArray;
  o: TAnyObject;
  s: string;
procedure main;
{ test body lives in a procedure: FPC trunk mis-captures variables in
  closures nested inside anonymous functions at program level }
begin
  { --- arrays --- }
  a := TAnyArray.Create([1, 2, 3]); ref := a;
  checkEq(a.ToString, '[1,2,3]', 'array ToString');
  checkEq(a.Length, 3, 'Length');
  a.Push(mkValue(4));
  checkEq(a.ToString, '[1,2,3,4]', 'Push');
  checkEq(a.Pop.ToString, '4', 'Pop returns last');
  checkEq(a.shift.ToString, '1', 'shift returns first');
  a.unshift(mkValue(0));
  checkEq(a.ToString, '[0,2,3]', 'unshift');
  checkEq(a.join('-'), '0-2-3', 'join');
  check(a.Includes(mkValue(2)), 'Includes 2');
  check(not a.Includes(mkValue(7)), 'not Includes 7');
  checkEq(a.Map(function(v: IValue): IValue begin result := mkValue(StrToInt(v.ToString) * 10) end).this.ToString,
          '[0,20,30]', 'Map');
  checkEq(a.find(function(v: IValue): Boolean begin result := v.ToString = '3' end).ToString, '3', 'find');
  a.splice(1, 1, []);
  checkEq(a.ToString, '[0,3]', 'splice delete');
  a.splice(1, 0, [5, 6]);
  checkEq(a.ToString, '[0,5,6,3]', 'splice insert');
  a.Length := 2;
  checkEq(a.ToString, '[0,5]', 'Length truncates');

  // empty array is valid JSON (was '' -> {"list":})
  checkEq(TAnyArray.Create([]).ToString, '[]', 'empty array ToString');

  { --- objects --- }
  o := TAnyObject.Create; ref := o;
  o['n'] := mkValue(1);
  o['s'] := mkValue('text');
  o['list'] := TAnyArray.Create([]);
  checkEq(o['n'].ToString, '1', 'object get');
  checkEq(o['missing'].ToString, void_0.ToString, 'missing key is void_0 (undefined)');
  checkEq(Length(o.GetKeys), 3, 'GetKeys count');
  o.DeleteKey('s');
  checkEq(o['s'].ToString, void_0.ToString, 'DeleteKey');

  { --- JSON round trip --- }
  s := ref.ToString;
  back := JSONParse(s);
  check(assigned(back), 'JSONParse of own output');
  if assigned(back) then
  begin
    checkEq(back.ToString, s, 'JSON round trip is stable');
    check(back is TAnyObject, 'parsed object type');
    if back is TAnyObject then
      check(TAnyObject(back as TAnyObject)['list'] is TAnyArray, 'empty array survives round trip');
  end;

  back := JSONParse('{"a":[1,2,{"b":"x"}],"t":true,"z":null}');
  check(assigned(back), 'JSONParse nested');
  if assigned(back) then
  begin
    checkEq((back as TAnyObject)['a'].ToString, '[1,2,{"b":"x"}]', 'nested array');
    checkEq((back as TAnyObject)['t'].ToString, 'true', 'boolean');
  end;

  checkEq(JSONParse('[]').ToString, '[]', 'parse empty array');
  checkEq(JSONParse('[ ]').ToString, '[]', 'parse empty array with space');
  checkEq(JSONParse('{}').ToString, '{}', 'parse empty object');
  checkEq(JSONParse('{"a":{},"b":[]}').ToString, JSONParse('{"a":{},"b":[]}').ToString, 'nested empties stable');
  check(Pos('"b":[]', JSONParse('{"a":{},"b":[]}').ToString) > 0, 'nested empty array kept');
  check(Pos('"a":{}', JSONParse('{"a":{},"b":[]}').ToString) > 0, 'nested empty object kept');

  { escaping }
  back := JSONParse('"q\"uote\\back\nline"');
  check(assigned(back), 'JSONParse string with escapes');

  finishTests;
end;

begin
  main;
end.
