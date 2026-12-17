module ReviewRunsHelper
  RUN_STATUS_CLASSES = {
    "pending" => "bg-slate-100 text-slate-700 ring-slate-300 dark:bg-slate-800 dark:text-slate-300 dark:ring-slate-600",
    "planning" => "bg-sky-50 text-sky-800 ring-sky-300 dark:bg-sky-950 dark:text-sky-300 dark:ring-sky-800",
    "reviewing" => "bg-indigo-50 text-indigo-800 ring-indigo-300 dark:bg-indigo-950 dark:text-indigo-300 dark:ring-indigo-800",
    "consolidating" => "bg-violet-50 text-violet-800 ring-violet-300 dark:bg-violet-950 dark:text-violet-300 dark:ring-violet-800",
    "completed" => "bg-emerald-50 text-emerald-800 ring-emerald-300 dark:bg-emerald-950 dark:text-emerald-300 dark:ring-emerald-800",
    "failed" => "bg-red-50 text-red-800 ring-red-300 dark:bg-red-950 dark:text-red-300 dark:ring-red-800"
  }.freeze

  STEP_STATUS_CLASSES = {
    "queued" => RUN_STATUS_CLASSES["pending"],
    "running" => RUN_STATUS_CLASSES["reviewing"],
    "succeeded" => RUN_STATUS_CLASSES["completed"],
    "failed" => RUN_STATUS_CLASSES["failed"]
  }.freeze

  SEVERITY_CLASSES = {
    "critical" => "bg-red-700 text-white ring-red-700 dark:bg-red-600 dark:ring-red-500",
    "high" => "bg-orange-100 text-orange-900 ring-orange-400 dark:bg-orange-950 dark:text-orange-200 dark:ring-orange-700",
    "medium" => "bg-amber-100 text-amber-900 ring-amber-400 dark:bg-amber-950 dark:text-amber-200 dark:ring-amber-700",
    "low" => "bg-sky-100 text-sky-900 ring-sky-300 dark:bg-sky-950 dark:text-sky-200 dark:ring-sky-800",
    "info" => "bg-slate-100 text-slate-700 ring-slate-300 dark:bg-slate-800 dark:text-slate-300 dark:ring-slate-600"
  }.freeze

  # Left accent on finding cards, so severity reads at a glance down the list.
  SEVERITY_ACCENTS = {
    "critical" => "border-l-red-600",
    "high" => "border-l-orange-500",
    "medium" => "border-l-amber-400",
    "low" => "border-l-sky-400",
    "info" => "border-l-slate-400"
  }.freeze

  DIFF_LINE_CLASSES = {
    file: "bg-slate-100 font-semibold text-slate-900 dark:bg-slate-800 dark:text-slate-100",
    meta: "text-slate-600 dark:text-slate-400",
    hunk: "bg-indigo-50 text-indigo-800 dark:bg-indigo-950/60 dark:text-indigo-300",
    added: "bg-emerald-50 text-emerald-900 dark:bg-emerald-950/50 dark:text-emerald-200",
    removed: "bg-red-50 text-red-900 dark:bg-red-950/50 dark:text-red-200",
    context: "text-slate-700 dark:text-slate-300"
  }.freeze

  def run_status_badge(run) = badge(run.status.humanize, RUN_STATUS_CLASSES.fetch(run.status), pulse: !run.terminal?)

  def step_status_badge(step) = badge(step.status.humanize, STEP_STATUS_CLASSES.fetch(step.status), pulse: step.running?)

  def severity_badge(finding) = badge(finding.severity.humanize, SEVERITY_CLASSES.fetch(finding.severity))

  def severity_accent(finding) = SEVERITY_ACCENTS.fetch(finding.severity)

  # Kept findings per severity, most severe first, skipping empty ones.
  def severity_counts(findings)
    tally = findings.map(&:severity).tally
    Finding::SEVERITIES.filter_map { |severity| [ severity, tally[severity] ] if tally[severity] }
  end

  def severity_chip(severity, count)
    badge("#{count} #{severity}", SEVERITY_CLASSES.fetch(severity))
  end

  # Share of the pipeline that has finished, for the progress bar.
  def pipeline_progress(run, steps)
    return 100 if run.terminal?
    return 0 if steps.empty?

    (steps.count(&:finished?) * 100 / steps.size.to_f).round
  end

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
