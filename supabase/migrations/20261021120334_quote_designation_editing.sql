begin;
create or replace function public.update_quote_designations(p_quote uuid,p_items jsonb)
returns uuid language plpgsql security invoker set search_path=public,pg_temp as $$
declare q quotes;line quote_items;entry jsonb;label text;n int;changed int:=0;begin
 if not current_account_has_access() or not action_allowed('invoices.update') then raise exception 'Modification de devis non autorisée';end if;
 select * into q from quotes where id=p_quote and tenant_owner_id=current_tenant_owner_id() for update;
 if not found then raise exception 'Devis introuvable';end if;
 if q.status='FACTURE' or exists(select 1 from invoices where quote_id=q.id and tenant_owner_id=q.tenant_owner_id) then raise exception 'Un devis converti en facture ne peut plus être modifié';end if;
 if jsonb_typeof(p_items) is distinct from 'array' then raise exception 'Liste de désignations invalide';end if;
 n:=jsonb_array_length(p_items);
 if n=0 or n>1000 then raise exception 'Liste de désignations invalide';end if;
 perform 1 from quote_items where quote_id=q.id and tenant_owner_id=q.tenant_owner_id order by id for update;
 if n<>(select count(*) from quote_items where quote_id=q.id and tenant_owner_id=q.tenant_owner_id) or n<>(select count(distinct x->>'id') from jsonb_array_elements(p_items) x) then raise exception 'Les lignes du devis ont changé. Rechargez le devis.';end if;
 for entry in select value from jsonb_array_elements(p_items) loop
  select * into line from quote_items where id=(entry->>'id')::uuid and quote_id=q.id and tenant_owner_id=q.tenant_owner_id;
  if not found then raise exception 'Ligne étrangère au devis';end if;
  label:=btrim(entry->>'description');
  if label is null or length(label)=0 or length(label)>4000 then raise exception 'Désignation vide ou trop longue';end if;
  if line.description is distinct from entry->>'expected_description' and line.description is distinct from label then raise exception 'Le devis a été modifié par un autre utilisateur. Rechargez avant de réessayer.';end if;
  if line.description is distinct from label then update quote_items set description=label where id=line.id;changed:=changed+1;end if;
 end loop;
 if changed>0 then insert into activity_logs(actor_id,tenant_owner_id,action,entity_type,entity_id,metadata) values(auth.uid(),q.tenant_owner_id,'UPDATE','quote',q.id,jsonb_build_object('changed_designations',changed));end if;
 return q.id;
end$$;
revoke all on function public.update_quote_designations(uuid,jsonb) from public,anon;
grant execute on function public.update_quote_designations(uuid,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
