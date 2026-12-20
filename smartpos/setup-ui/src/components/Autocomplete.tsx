import {
  Combobox,
  ComboboxContent,
  ComboboxEmpty,
  ComboboxInput,
  ComboboxItem,
  ComboboxList,
} from "@/components/ui/combobox"

export type OpcaoAutocomplete = {
  value: string
  label: string
}

type Props = {
  id?: string
  value: string
  opcoes: OpcaoAutocomplete[]
  placeholder: string
  disabled?: boolean
  onValueChange: (valor: string) => void
}

export function Autocomplete({ id, value, opcoes, placeholder, disabled, onValueChange }: Props) {
  const selecionada = opcoes.find((opcao) => opcao.value === value) ?? null

  return (
    <Combobox
      items={opcoes}
      value={selecionada}
      disabled={disabled}
      autoHighlight
      itemToStringLabel={(opcao) => opcao.label}
      itemToStringValue={(opcao) => opcao.label}
      isItemEqualToValue={(a, b) => a.value === b.value}
      onValueChange={(opcao) => {
        if (opcao) onValueChange(opcao.value)
      }}
    >
      <ComboboxInput id={id} className="w-full" placeholder={placeholder} disabled={disabled} />
      <ComboboxContent>
        <ComboboxEmpty>Nenhum item encontrado.</ComboboxEmpty>
        <ComboboxList>
          {(opcao: OpcaoAutocomplete) => (
            <ComboboxItem key={opcao.value} value={opcao}>
              {opcao.label}
            </ComboboxItem>
          )}
        </ComboboxList>
      </ComboboxContent>
    </Combobox>
  )
}
