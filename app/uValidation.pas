unit uValidation;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses SysUtils;
type EValidation = class(Exception);
function RequiredText(const S, LabelText: string; MaxChars: Integer): string;
function PositiveId(const S: string): LongInt;
function DecimalValue(const S, LabelText: string; Minimum, Maximum: Currency;
  BlankIsZero: Boolean = False): Currency;
procedure CheckPercentages(Increase, Decrease: Currency);
function LiteralPattern(const S: string): string;
implementation
function RequiredText(const S, LabelText: string; MaxChars: Integer): string;
var I, Count: Integer;
begin
 Result := Trim(S); Count := 0;
 for I := 1 to Length(Result) do
  if (Ord(Result[I]) and $C0) <> $80 then Inc(Count);
 if (Result = '') or (Count > MaxChars) then
  raise EValidation.CreateFmt('%s : 1 à %d caractères requis.', [LabelText, MaxChars]);
end;
function PositiveId(const S: string): LongInt;
begin
 if not TryStrToInt(Trim(S), Result) or (Result <= 0) then
  raise EValidation.Create('Un identifiant entier strictement positif est requis.');
end;
function DecimalValue(const S, LabelText: string; Minimum, Maximum: Currency;
 BlankIsZero: Boolean): Currency;
var T: string; FS: TFormatSettings; I, Digits: Integer; AfterDot: Boolean;
begin
 T := Trim(S);
 if (T = '') and BlankIsZero then Exit(0);
 T := StringReplace(T, ',', '.', [rfReplaceAll]);
 AfterDot := False; Digits := 0;
 for I := 1 to Length(T) do
 begin
  if T[I] = '.' then begin
   if AfterDot then raise EValidation.CreateFmt('%s : nombre invalide.', [LabelText]);
   AfterDot := True;
  end else if T[I] in ['0'..'9'] then begin
   if AfterDot then Inc(Digits);
  end else raise EValidation.CreateFmt('%s : nombre positif requis, sans séparateur de milliers.', [LabelText]);
 end;
 FS := DefaultFormatSettings; FS.DecimalSeparator := '.';
 if (Digits > 2) or not TryStrToCurr(T, Result, FS) then
  raise EValidation.CreateFmt('%s : nombre requis, maximum deux décimales.', [LabelText]);
 if (Result < Minimum) or (Result > Maximum) then
  raise EValidation.CreateFmt('%s : valeur hors limites.', [LabelText]);
end;
procedure CheckPercentages(Increase, Decrease: Currency);
begin
 if (Increase < 0) or (Increase > 99999.99) or (Decrease < 0) or (Decrease > 100)
 or ((Increase > 0) and (Decrease > 0)) or ((Increase = 0) and (Decrease = 0)) then
  raise EValidation.Create('Renseignez une seule variation positive ; diminution au maximum 100 %.');
end;
function LiteralPattern(const S: string): string;
begin
 Result := StringReplace(Trim(S), '!', '!!', [rfReplaceAll]);
 Result := StringReplace(Result, '%', '!%', [rfReplaceAll]);
 Result := '%' + StringReplace(Result, '_', '!_', [rfReplaceAll]) + '%';
end;
end.
