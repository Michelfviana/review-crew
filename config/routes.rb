Rails.application.routes.draw do
  resource :session
  resource :registration, only: %i[ new create ]
  resources :passwords, only: %i[ new create ]
  get "passwords/edit", to: "passwords#edit", as: :edit_password
  post "passwords/reset", to: "passwords#update", as: :reset_password
  resources :review_runs, only: %i[ index new create show ]

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  root "review_runs#index"
end
