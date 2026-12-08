max_threads_count = ENV.fetch("RAILS_MAX_THREADS", 5)
min_threads_count = ENV.fetch("RAILS_MIN_THREADS") { max_threads_count }
threads min_threads_count, max_threads_count

worker_timeout 3600 if ENV.fetch("RAILS_ENV", "development") == "development"

# 多进程：默认只开线程（单进程）。要提升 CPU 利用率时设 WEB_CONCURRENCY>0，
# 前提是缓存走 Redis（否则限流计数、页面缓存在进程间各算各的）。
worker_count = ENV.fetch("WEB_CONCURRENCY", "0").to_i
if worker_count.positive?
  workers worker_count
  preload_app!
end

port ENV.fetch("PORT", 3000)
environment ENV.fetch("RAILS_ENV", "development")
pidfile ENV.fetch("PIDFILE", "tmp/pids/server.pid")

plugin :tmp_restart
