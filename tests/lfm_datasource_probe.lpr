program LfmDataSourceProbe;
{$mode objfpc}{$H+}

// Stream the real TDataSource definitions without a GUI or a database.
// OnDataChange is a form method, tested by the full UI; omit it here.
uses Classes, SysUtils, DB;

procedure CheckForm(const Filename: string);
var
  Lines, Definition: TStringList;
  TextStream: TStringStream;
  BinaryStream: TMemoryStream;
  Component: TComponent;
  Line, ComponentName: string;
  Index, Count: Integer;
  InDataSource: Boolean;
begin
  Lines := TStringList.Create;
  Definition := TStringList.Create;
  try
    Lines.LoadFromFile(Filename);
    InDataSource := False;
    Count := 0;
    for Index := 0 to Lines.Count - 1 do begin
      Line := Trim(Lines[Index]);
      if not InDataSource then begin
        if (Pos('object ', Line) = 1) and (Pos(': TDataSource', Line) > 0) then begin
          Definition.Clear;
          ComponentName := Line;
          InDataSource := True;
        end else
          Continue;
      end;
      if Pos('OnDataChange =', Line) <> 1 then
        Definition.Add(Line);
      if Line <> 'end' then Continue;
      TextStream := TStringStream.Create(Definition.Text);
      BinaryStream := TMemoryStream.Create;
      Component := nil;
      try
        ObjectTextToBinary(TextStream, BinaryStream);
        BinaryStream.Position := 0;
        Component := BinaryStream.ReadComponent(nil);
        if not (Component is TDataSource) then
          raise Exception.Create('Expected a TDataSource');
        WriteLn('PASS ', Filename, ': ', ComponentName);
        Inc(Count);
      finally
        Component.Free;
        BinaryStream.Free;
        TextStream.Free;
      end;
      InDataSource := False;
    end;
    if InDataSource or (Count = 0) then
      raise Exception.Create('Missing or incomplete TDataSource definition: ' + Filename);
  finally
    Definition.Free;
    Lines.Free;
  end;
end;

var Index: Integer;
begin
  try
    if ParamCount = 0 then
      raise Exception.Create('Usage: lfm_datasource_probe form1.lfm [form2.lfm ...]');
    RegisterClass(TDataSource);
    for Index := 1 to ParamCount do CheckForm(ParamStr(Index));
  except
    on E: Exception do begin
      WriteLn(StdErr, E.ClassName, ': ', E.Message);
      Halt(1);
    end;
  end;
end.
