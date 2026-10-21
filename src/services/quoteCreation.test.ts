import {beforeEach,it,expect,vi} from 'vitest'
const api=vi.hoisted(()=>({rpc:vi.fn(),from:vi.fn(),select:vi.fn(),eq:vi.fn(),single:vi.fn()}));
vi.mock('./supabase',()=>({supabase:api}));
vi.mock('./repository',()=>({invalidateBillingDocuments:vi.fn()}));
import {createBillingOnce} from './agencyWorkflow'
beforeEach(()=>{vi.clearAllMocks();api.from.mockReturnValue(api);api.select.mockReturnValue(api);api.eq.mockReturnValue(api)});
it('reads two quotes for the same client using the unambiguous project relationship',async()=>{api.rpc.mockResolvedValueOnce({data:'q1',error:null}).mockResolvedValueOnce({data:'q2',error:null});api.single.mockResolvedValueOnce({data:{id:'q1',client_id:'same-client'},error:null}).mockResolvedValueOnce({data:{id:'q2',client_id:'same-client'},error:null});expect((await createBillingOnce('op1','DEVIS',{client_id:'same-client'})).id).toBe('q1');expect((await createBillingOnce('op2','DEVIS',{client_id:'same-client'})).id).toBe('q2');expect(api.select).toHaveBeenCalledWith('*,clients(name,email,address),projects!quotes_project_id_fkey(name),quote_items(*)')});
it('does not call creation again when post-save reading fails',async()=>{api.rpc.mockResolvedValue({data:'q1',error:null});api.single.mockResolvedValue({data:null,error:{message:'network error'}});await expect(createBillingOnce('op1','DEVIS',{client_id:'c'})).rejects.toThrow('enregistré');expect(api.rpc).toHaveBeenCalledTimes(1)});
