program data_integration;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces, Forms, SysUtils, Classes, DB, SQLDB, uDataModule, uValidation, uDbSession;
type
 TChecks = class
  Confirm: Boolean;
  ConfirmCalls: Integer;
  function OwnerConfirm(Id,B,L: LongInt): Boolean;
  function PropertyConfirm(Id: LongInt): Boolean;
 end;
function TChecks.OwnerConfirm(Id,B,L: LongInt): Boolean;
begin Inc(ConfirmCalls); Result := Confirm; end;
function TChecks.PropertyConfirm(Id: LongInt): Boolean;
begin Inc(ConfirmCalls); Result := Confirm; end;
var D: TAppData; C: TChecks; Q: TSQLQuery; Other: TDbSession; I, Expected, BaseCount, Id: Integer; Config: string;
procedure Check(Ok: Boolean; const Name: string);
begin
 if not Ok then raise Exception.Create('FAIL '+Name);
 WriteLn('PASS ',Name);
end;
procedure Exec(const SQL: string);
var R: TSQLQuery;
begin R := D.Session.Query(SQL); try R.ExecSQL; finally R.Free; end; D.Session.Commit; end;
function Scalar(const SQL: string): string;
var R: TSQLQuery;
begin R := D.Session.Query(SQL); try R.Open; Result := R.Fields[0].AsString; finally R.Free; end; end;
procedure Fresh;
begin D.RefreshAll; end;
procedure SelectOwner(OwnerId: Integer);
begin Check(D.Owners.Locate('id_proprietaire',OwnerId,[]),'owner locate'); end;
procedure SelectProperty(PropertyId: Integer);
begin Check(D.Properties.Locate('id_bien',PropertyId,[]),'property locate'); end;
begin
 if ParamCount<>1 then begin WriteLn('Usage: data_integration config.ini'); Halt(2); end;
 Config := ExpandFileName(ParamStr(1));
 Application.Initialize;
 D := TAppData.Create(nil); C := TChecks.Create;
 try
  try
   D.Session.Connect(Config); Fresh;
   Check(D.Session.Connected,'SQLDB connection');
   Check(Scalar('SELECT COUNT(*) FROM proprietaire WHERE id_proprietaire IN (900101,900102)')='0','fixtures absent');
   BaseCount := StrToInt(Scalar('SELECT COUNT(*) FROM bien'));
   Exec('INSERT INTO proprietaire(id_proprietaire,nom,domicile) VALUES '+
    '(900101,''SQLDBTest A'',''Adresse A''),(900102,''SQLDBTest B'',''Adresse B'')');
   Exec('INSERT INTO bien(id_bien,proprietaire_id,genre,commune,prix,superficie) VALUES '+
    '(900101,900101,''maison'',''TEST A'',1000,65),(900102,900101,''appartement'',''TEST A'',200,70),'+
    '(900103,900102,''maison'',''TEST B'',300,75)');
   Exec('INSERT INTO location(id_location,bien_id,locataire_id,date_debut) VALUES '+
    '(900101,900101,1,''2026-01-01''),(900102,900102,1,''2026-01-01''),(900103,900103,1,''2026-01-01'')');
   Fresh;
   D.ConfirmOwnerDelete := @C.OwnerConfirm; D.ConfirmPropertyDelete := @C.PropertyConfirm;
   D.AddOwner('SQLDB side insert','Zoé','Adresse ajout'); Fresh;
   Id := D.ResolveOwner('','SQLDB side insert','Zoé','Adresse ajout');
   Check(Id>0,'side owner insert and unique lookup');
   Check(D.Owners.FieldByName('id_proprietaire').AsInteger=Id,'new owner selection preserved');
   C.Confirm := True; D.DeleteOwner(Id); Fresh;
   D.Owners.Append; D.Owners.FieldByName('nom').AsString := 'Insertion annulée'; D.Owners.Cancel;
   Check(Scalar('SELECT COUNT(*) FROM proprietaire WHERE nom=''Insertion annulée''')='0','navigator cancel does not write');
   SelectOwner(900101); D.Owners.Edit;
   D.Owners.FieldByName('prenom').AsString := 'Émile D''Haene'; D.Owners.Post; Fresh;
   Check(Scalar('SELECT prenom FROM proprietaire WHERE id_proprietaire=900101')='Émile D''Haene','navigator edit, accents, apostrophe committed');
   D.Session.Disconnect; D.Session.Connect(Config); Fresh;
   Check(Scalar('SELECT prenom FROM proprietaire WHERE id_proprietaire=900101')='Émile D''Haene','SQLDB reconnect persistence');
   SelectOwner(900101); D.Owners.Edit; D.Owners.FieldByName('nom').AsString := '';
   try D.Owners.Post; raise Exception.Create('blank name accepted');
   except on E: EValidation do WriteLn('PASS blank name rejected'); end;
   D.Owners.Cancel;
   for I := 0 to 31 do begin
    D.SearchNom := ''; D.SearchDomicile := ''; D.SearchCommune := ''; D.SearchPrix := ''; D.SearchSurface := '';
    if I and 1 <> 0 then D.SearchNom := 'sqldbtest';
    if I and 2 <> 0 then D.SearchDomicile := 'adresse a';
    if I and 4 <> 0 then D.SearchCommune := 'test a';
    if I and 8 <> 0 then D.SearchPrix := '1000,00';
    if I and 16 <> 0 then D.SearchSurface := '65.00';
    if I=0 then Expected := BaseCount+3
    else if I and 24 <> 0 then begin
     if I and 7 <> 0 then Expected := 1 else Expected := 2;
    end else if I and 6 <> 0 then Expected := 2 else Expected := 3;
    D.RefreshSearch; D.Search.Last;
    Check(D.Search.RecordCount=Expected,Format('actual bound search combination %d',[I]));
    D.Session.Commit;
   end;
   D.SearchNom := ''' OR 1=1 --'; D.SearchDomicile := ''; D.SearchCommune := ''; D.SearchPrix := ''; D.SearchSurface := '';
   D.RefreshSearch; Check(D.Search.IsEmpty,'bound injection-looking text is literal');
   D.SearchNom := '%'; D.RefreshSearch; Check(D.Search.IsEmpty,'bound LIKE percent is literal');
   D.SearchNom := '';
   D.FilterProperties('TEST A');
   Check(D.Properties.RecordCount=2,'commune filter');
   Check(D.AverageText=FormatFloat('0.00',StrToFloat(Scalar('SELECT AVG(prix) FROM bien'))),'average global');
   SelectProperty(900101); D.Properties.Edit;
   D.Properties.FieldByName('commune').AsString := 'TEST C'; D.Properties.Post; Fresh;
   Check(D.Communes.IndexOf('TEST C')>=0,'commune after edit');
   D.FilterProperties(''); SelectProperty(900101);
   D.AdjustPrice(900101,10,0);
   Check(Scalar('SELECT prix FROM bien WHERE id_bien=900101')='1100','bound server CALL +10 persisted');
   D.AdjustPrice(900101,0,15);
   Check(Scalar('SELECT prix FROM bien WHERE id_bien=900101')='935','bound server CALL -15 persisted');
   D.FilterProperties(''); SelectProperty(900101);
   D.Properties.Edit; D.Properties.FieldByName('prix').AsCurrency := 1200; D.Properties.Post; Fresh;
   Check(Scalar('SELECT prix FROM bien WHERE id_bien=900101')='1200','navigator property post committed');
   // A second session changes the same row: optimistic UPDATE must reject stale data.
   SelectProperty(900101); D.Properties.Edit; D.Properties.FieldByName('prix').AsCurrency := 1300;
   Other := TDbSession.Create(nil);
   try
    Other.Connect(Config);
    Q := Other.Query('UPDATE bien SET prix=:prix WHERE id_bien=:id');
    try
     Q.ParamByName('prix').AsCurrency := 1250;
     Q.ParamByName('id').AsInteger := 900101;
     Q.ExecSQL; Other.Commit;
    finally Q.Free; end;
   finally Other.Free; end;
   try D.Properties.Post; raise Exception.Create('stale update accepted');
   except on E: EDatabaseError do begin
    WriteLn('PASS optimistic concurrency rejected stale edit'); D.Recover(E);
   end; end;
   D.Session.Connect(Config); Fresh;
   Check(Scalar('SELECT prix FROM bien WHERE id_bien=900101')='1250','concurrent change preserved');
   // Insert through actual cached query and retrieve auto-generated ID from server.
   D.Properties.Append;
   D.Properties.FieldByName('proprietaire_id').AsInteger := 900102;
   D.Properties.FieldByName('genre').AsString := 'maison';
   D.Properties.FieldByName('commune').AsString := 'TEST INSERT';
   D.Properties.FieldByName('prix').AsCurrency := 400;
   D.Properties.FieldByName('superficie').AsCurrency := 80;
   D.Properties.Post; Fresh;
   Id := StrToInt(Scalar('SELECT id_bien FROM bien WHERE proprietaire_id=900102 AND commune=''TEST INSERT'''));
   Check(D.Communes.IndexOf('TEST INSERT')>=0,'navigator insert refresh commune');
   SelectProperty(Id); C.Confirm := True; D.Properties.Delete; Fresh;
   Check(D.Communes.IndexOf('TEST INSERT')<0,'navigator delete refresh commune');
   C.Confirm := False; C.ConfirmCalls := 0;
   try D.DeleteOwner(900101); except on E: EAbort do ; end;
   Check((C.ConfirmCalls=1) and (Scalar('SELECT COUNT(*) FROM proprietaire WHERE id_proprietaire=900101')='1'),'side delete cancel, single confirmation');
   C.Confirm := True; C.ConfirmCalls := 0;
   D.DeleteOwner(900101); Fresh;
   Check((C.ConfirmCalls=1) and (Scalar('SELECT COUNT(*) FROM bien WHERE proprietaire_id=900101')='0') and
    (Scalar('SELECT COUNT(*) FROM location WHERE id_location IN (900101,900102)')='0'),'side delete committed cascade');
   SelectOwner(900102); C.ConfirmCalls := 0; D.Owners.Delete; Fresh;
   Check((C.ConfirmCalls=1) and (Scalar('SELECT COUNT(*) FROM location WHERE id_location=900103')='0'),'navigator delete committed cascade');
   Check(StrToInt(Scalar('SELECT COUNT(*) FROM bien'))=BaseCount,'seed property count unchanged');
   WriteLn('PASS SQLDB integration complete');
  except on E: Exception do begin WriteLn(D.Session.SafeError(E)); Halt(1); end; end;
 finally C.Free; D.Free; end;
end.
