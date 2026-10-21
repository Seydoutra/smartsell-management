// @vitest-environment jsdom
import {beforeEach,describe,it,expect,vi} from 'vitest'
import {render,screen,fireEvent,waitFor,cleanup} from '@testing-library/react'
import QuoteDesignationEditor from './QuoteDesignationEditor'
import type {Quote} from './types/models'
const api=vi.hoisted(()=>({updateQuoteDesignations:vi.fn()}));
vi.mock('./services/repository',()=>api);
const quote={id:'q',number:'DEV-1',status:'BROUILLON',total:500,quote_items:[{id:'line',description:'Ancienne désignation',quantity:5,unit_price:100,tax_rate:0}]} as Quote;
beforeEach(()=>{cleanup();vi.clearAllMocks()});
describe('quote designations',()=>{
 it('hides edit control without update rights',()=>{render(<QuoteDesignationEditor quote={quote} canEdit={false} onSaved={()=>{}}/>);expect(screen.queryByText('Modifier les désignations')).toBeNull()});
 it('changes description only and returns refreshed document',async()=>{const updated={...quote,quote_items:[{...quote.quote_items![0],description:'Nouvelle désignation'}]},saved=vi.fn();api.updateQuoteDesignations.mockResolvedValue(updated);render(<QuoteDesignationEditor quote={quote} canEdit onSaved={saved}/>);fireEvent.click(screen.getByText('Modifier les désignations'));fireEvent.change(screen.getByLabelText('Désignation 1'),{target:{value:'Nouvelle désignation'}});fireEvent.click(screen.getByText('Enregistrer les désignations'));await waitFor(()=>expect(saved).toHaveBeenCalledWith(updated));expect(api.updateQuoteDesignations).toHaveBeenCalledWith('q',[{id:'line',description:'Nouvelle désignation',expected_description:'Ancienne désignation'}]);expect(screen.getByRole('status').textContent).toContain('PDF sont à jour')});
 it('retains the typed text after a rejection',async()=>{api.updateQuoteDesignations.mockRejectedValue(new Error('Devis modifié par un autre utilisateur'));render(<QuoteDesignationEditor quote={quote} canEdit onSaved={()=>{}}/>);fireEvent.click(screen.getByText('Modifier les désignations'));fireEvent.change(screen.getByLabelText('Désignation 1'),{target:{value:'Texte à conserver'}});fireEvent.click(screen.getByText('Enregistrer les désignations'));expect(await screen.findByRole('alert')).toHaveProperty('textContent','Devis modifié par un autre utilisateur');expect((screen.getByLabelText('Désignation 1') as HTMLTextAreaElement).value).toBe('Texte à conserver')});
 it('does not offer edits for a converted quote',()=>{render(<QuoteDesignationEditor quote={{...quote,status:'FACTURE'}} canEdit onSaved={()=>{}}/>);expect(screen.queryByText('Modifier les désignations')).toBeNull()});
});
