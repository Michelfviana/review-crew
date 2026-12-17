module ReviewRunsHelper
  RUN_STATUS_CLASSES = {
    "pending" => "bg-slate-100 text-slate-700 ring-slate-300",
    "planning" => "bg-sky-50 text-sky-800 ring-sky-300",
    "reviewing" => "bg-indigo-50 text-indigo-800 ring-indigo-300",
    "consolidating" => "bg-violet-50 text-violet-800 ring-violet-300",
    "completed" => "bg-emerald-50 text-emerald-800 ring-emerald-300",
    "failed" => "bg-red-50 text-red-800 ring-red-300"
  }.freeze

  STEP_STATUS_CLASSES = {
    "queued" => RUN_STATUS_CLASSES["pending"],
    "running" => RUN_STATUS_CLASSES["reviewing"],
    "succeeded" => RUN_STATUS_CLASSES["completed"],
    "failed" => RUN_STATUS_CLASSES["failed"]
  }.freeze

  SEVERITY_CLASSES = {
    "critical" => "bg-red-700 text-white ring-red-700",
    "high" => "bg-orange-100 text-orange-900 ring-orange-400",
    "medium" => "bg-amber-100 text-amber-900 ring-amber-400",
    "low" => "bg-sky-100 text-sky-900 ring-sky-300",
    "info" => "bg-slate-100 text-slate-700 ring-slate-300"
  }.freeze

  DIFF_LINE_CLASSES = {
    file: "bg-slate-100 font-semibold text-slate-900",
    meta: "text-slate-600",
    hunk: "bg-indigo-50 text-indigo-800",
    added: "bg-emerald-50 text-emerald-900",
    removed: "bg-red-50 text-red-900",
    context: "text-slate-700"
  }.freeze

  def run_status_badge(run) = badge(run.status.humanize, RUN_STATUS_CLASSES.fetch(run.status), pulse: !run.terminal?)

  def step_status_badge(step) = badge(step.status.humanize, STEP_STATUS_CLASSES.fetch(step.status), pulse: step.running?)

  def severity_badge(finding) = badge(finding.severity.humanize, SEVERITY_CLASSES.fetch(finding.severity))

  def role_name(role) = role == "rails_conventions" ? "Rails conventions" : role.humanize

  def format_seconds(seconds)
    return "—" unless seconds
    return "#{seconds.round(1)} s" if seconds < 60

    minutes, rest = seconds.round.divmod(60)
    "#{minutes} min #{rest} s"
  end

  def format_latency(milliseconds)
    return "—" unless milliseconds

    milliseconds < 1000 ? "#{milliseconds} ms" : format_seconds(milliseconds / 1000.0)
  end

  # Classifies each diff line. Headers are only recognised outside a hunk, so a
  # removed line that starts with "--" is not mistaken for a file header.
  def diff_lines(diff)
    in_hunk = false

    diff.to_s.each_line(chomp: true).map do |line|
      kind =
        if line.start_with?("diff --git ")
          in_hunk = false
          :file
        elsif line.start_with?("@@")
          in_hunk = true
          :hunk
        elsif !in_hunk && line.start_with?("index ", "--- ", "+++ ", "new file", "deleted file", "rename ", "similarity ")
          :meta
        elsif line.start_with?("+")
          :added
        elsif line.start_with?("-")
          :removed
        else
          :context
        end

      [ kind, line ]
    end
  end

  private
    def badge(label, colors, pulse: false)
      dot = tag.span(class: "size-1.5 rounded-full bg-current motion-safe:animate-pulse", aria: { hidden: true }) if pulse

      tag.span(class: "inline-flex items-center gap-1.5 rounded-full px-2.5 py-0.5 text-xs font-semibold ring-1 ring-inset #{colors}") do
        safe_join([ dot, label ].compact)
      end
    end
end
