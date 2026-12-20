program TreeBenchmark;

{$mode objfpc}{$H+}
//{$optimization all}
{$optimization LEVEL1}
{$optimization LEVEL2}
{$optimization LEVEL3}
//{$optimization NOLEVEL1}   // выключить какую-то
{$optimization LOOPUNROLL}
{$optimization CSE}        // common subexpression elimination
{$optimization DFA}        // data flow analysis
uses
  SysUtils, Math;

const
  N_INITIAL    = 1200000;
  N_OPERATIONS = 1200000;
  STR_LEN      = 24;

type
  PNode = ^TNode;
  TNode = record
    Key:   string;
    Value: QWord;
    Left:  PNode;
    Right: PNode;
  end;

function RandomString: string;
const
  Chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
var
  i: Integer;
begin
  SetLength(Result, STR_LEN);
  for i := 1 to STR_LEN do
    Result[i] := Chars[Random(Length(Chars)) + 1];
end;

procedure Insert(var Root: PNode; const Key: string; Value: QWord);
begin
  if Root = nil then
  begin
    New(Root);
    Root^.Key   := Key;
    Root^.Value := Value;
    Root^.Left  := nil;
    Root^.Right := nil;
    Exit;
  end;

  if Key < Root^.Key then
    Insert(Root^.Left, Key, Value)
  else if Key > Root^.Key then
    Insert(Root^.Right, Key, Value);
end;

function Find(Root: PNode; const Key: string): QWord;
begin
  if Root = nil then Exit(0);
  if Key = Root^.Key then Exit(Root^.Value);
  if Key < Root^.Key then
    Result := Find(Root^.Left, Key)
  else
    Result := Find(Root^.Right, Key);
end;

procedure DisposeTree(var Node: PNode);
begin
  if Node = nil then Exit;
  DisposeTree(Node^.Left);
  DisposeTree(Node^.Right);
  Dispose(Node);
  Node := nil;
end;

var
  Root: PNode = nil;
  StartTime: TDateTime;
  i, ops: Integer;
  Key: string;
  r: Integer;
  Checksum: QWord = 0; // сумма результатов поиска: без неё компилятор вправе выкинуть поиск
begin
  Randomize;
  StartTime := Now;

  Write('Заполнение дерева ');
  for i := 1 to N_INITIAL do
  begin
    Insert(Root, RandomString, QWord(i));
    if i mod 100000 = 0 then Write('.');
  end;
  WriteLn;

  ops := 0;
  while ops < N_OPERATIONS do
  begin
    r := Random(10);
    Key := RandomString;

    case r of
      0..4: Checksum := Checksum + Find(Root, Key);   // ~50% поиск
      5..6: Insert(Root, Key, QWord(ops + 10000000)); // ~20% вставка
      7..9: Checksum := Checksum + Find(Root, Key);   // ~30% имитация удаления
    end;

    Inc(ops);
  end;

  WriteLn(Format('Время: %.2f секунд', [(Now - StartTime) * 86400.0]));
  WriteLn('Контрольная сумма: ', Checksum);
  DisposeTree(Root);
  ReadLn;  // чтобы консоль не закрывалась сразу (опционально)
end.
