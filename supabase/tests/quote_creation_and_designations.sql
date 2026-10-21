begin;
select set_config('request.jwt.claims','{"sub":"82695991-e968-4765-917a-c4d83c846aaf","role":"authenticated"}',true);
create temporary table quote_test_client as
 with c as(insert into clients(name,tenant_owner_id) values('TEST rollback deux devis','82695991-e968-4765-917a-c4d83c846aaf') returning id) select id from c;
grant select on quote_test_client to authenticated;
set local role authenticated;
do $$declare c uuid;q1 uuid;q2 uuid;line_id uuid;payload jsonb;op uuid:=gen_random_uuid();old_total numeric;begin
 select id into c from quote_test_client;
 payload:=jsonb_build_object('client_id',c,'project_id',null,'date',current_date+15,'currency','GNF','discount',0,'items',jsonb_build_array(jsonb_build_object('description','Ancienne désignation','quantity',2,'unit_price',500,'tax_rate',0)));
 q1:=create_billing_document_once(op,'DEVIS',payload);
 q2:=create_billing_document_once(gen_random_uuid(),'DEVIS',payload);
 if q1=q2 or (select count(*) from quotes where client_id=c)<>2 then raise exception 'Deux devis distincts attendus pour le même client';end if;
 if create_billing_document_once(op,'DEVIS',payload)<>q1 then raise exception 'Réessai du devis non idempotent';end if;
 select id into line_id from quote_items where quote_id=q1;
 select total into old_total from quotes where id=q1;
 perform update_quote_designations(q1,jsonb_build_array(jsonb_build_object('id',line_id,'description','Nouvelle désignation','expected_description','Ancienne désignation')));
 if (select description from quote_items where id=line_id)<>'Nouvelle désignation' or (select total from quotes where id=q1)<>old_total or (select quantity from quote_items where id=line_id)<>2 or (select unit_price from quote_items where id=line_id)<>500 then raise exception 'Les montants ou désignations sont incorrects';end if;
 begin
  perform update_quote_designations(q1,jsonb_build_array(jsonb_build_object('id',line_id,'description','Autre modification','expected_description','Ancienne désignation')));
  raise exception 'Conflit non détecté';
 exception when others then if sqlerrm<>'Le devis a été modifié par un autre utilisateur. Rechargez avant de réessayer.' then raise;end if;end;
 begin
  perform update_quote_designations(q2,jsonb_build_array(jsonb_build_object('id',line_id,'description','Autre devis','expected_description','Nouvelle désignation')));
  raise exception 'Ligne étrangère acceptée';
 exception when others then if sqlerrm<>'Ligne étrangère au devis' then raise;end if;end;
 update quotes set status='FACTURE' where id=q2;
 begin
  perform update_quote_designations(q2,jsonb_build_array(jsonb_build_object('id',line_id,'description','Interdit','expected_description','Nouvelle désignation')));
  raise exception 'Devis converti modifié';
 exception when others then if sqlerrm<>'Un devis converti en facture ne peut plus être modifié' then raise;end if;end;
 perform set_config('request.jwt.claims','{"sub":"7d990c48-2c8c-4a00-840c-2f6bb02bbde6","role":"authenticated"}',true);
 begin
  perform update_quote_designations(q1,'[]');
  raise exception 'Droits non respectés';
 exception when others then if sqlerrm<>'Modification de devis non autorisée' then raise;end if;end;
end$$;
select 'Two quotes per client, retry, designation editing, amounts, conflicts, converted quotes and restricted rights PASSED (rollback)' as result;
rollback;
