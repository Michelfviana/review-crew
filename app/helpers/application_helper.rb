module ApplicationHelper
  BUTTON_BASE = "inline-flex items-center justify-center gap-2 rounded-lg px-4 py-2.5 text-sm font-semibold " \
                "cursor-pointer transition-colors focus-visible:outline-2 focus-visible:outline-offset-2 " \
                "focus-visible:outline-indigo-600 dark:focus-visible:outline-indigo-400"

  def primary_button_classes = "#{BUTTON_BASE} bg-indigo-600 text-white shadow-sm hover:bg-indigo-500 dark:bg-indigo-500 dark:hover:bg-indigo-400"

  def secondary_button_classes
    "#{BUTTON_BASE} bg-white text-slate-700 ring-1 ring-inset ring-slate-300 hover:bg-slate-50 " \
    "dark:bg-slate-800 dark:text-slate-200 dark:ring-slate-600 dark:hover:bg-slate-700"
  end

  def field_classes
    "mt-1.5 block w-full rounded-lg border border-slate-400 bg-white px-3 py-2 text-slate-900 shadow-sm " \
    "focus:border-indigo-600 focus:outline-2 focus:outline-indigo-600 " \
    "dark:border-slate-600 dark:bg-slate-900 dark:text-slate-100 dark:focus:border-indigo-400 dark:focus:outline-indigo-400"
  end

  def label_classes = "block text-sm font-medium text-slate-800 dark:text-slate-200"

  def link_classes
    "font-medium text-indigo-700 underline underline-offset-2 hover:no-underline rounded-sm " \
    "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-indigo-600 " \
    "dark:text-indigo-300 dark:focus-visible:outline-indigo-400"
  end

  # Surfaces: cards, panels and list containers.
  def card_classes = "rounded-xl bg-white shadow-sm ring-1 ring-slate-200 dark:bg-slate-900 dark:ring-slate-800"

  def muted_text_classes = "text-slate-600 dark:text-slate-400"

  def empty_state_classes
    "rounded-xl border-2 border-dashed border-slate-300 bg-white text-center text-sm text-slate-600 " \
    "dark:border-slate-700 dark:bg-slate-900/50 dark:text-slate-400"
  end
end
