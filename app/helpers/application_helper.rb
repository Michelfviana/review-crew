module ApplicationHelper
  BUTTON_BASE = "inline-flex items-center justify-center rounded-lg px-4 py-2.5 text-sm font-semibold " \
                "cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-indigo-600"

  def primary_button_classes = "#{BUTTON_BASE} bg-indigo-600 text-white shadow-sm hover:bg-indigo-500"

  def secondary_button_classes = "#{BUTTON_BASE} bg-white text-slate-700 ring-1 ring-inset ring-slate-300 hover:bg-slate-50"

  def field_classes
    "mt-1.5 block w-full rounded-lg border border-slate-400 bg-white px-3 py-2 text-slate-900 shadow-sm " \
    "focus:border-indigo-600 focus:outline-2 focus:outline-indigo-600"
  end

  def link_classes
    "font-medium text-indigo-700 underline underline-offset-2 hover:no-underline rounded-sm " \
    "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-indigo-600"
  end
end
