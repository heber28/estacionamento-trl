Rails.application.routes.draw do
  resource :session, only: %i[ new create destroy ]
  resource :password, only: %i[ edit update ]
  resources :users, only: %i[ index new create edit update ]
  resources :tickets, only: %i[ index show new create destroy ] do
    collection do
      get :history
      get :lookup
    end
    resource :checkout, only: %i[ new create ]
  end
  resources :lost_tickets, only: %i[ new create ]
  resources :price_tables
  resources :other_receipts, only: %i[ index create destroy ]
  resources :shift_closings, only: %i[ index show new create ] do
    get :report, on: :collection
  end
  resources :shift_other_receipts, only: %i[ edit update destroy ]
  resources :shift_tickets, only: %i[ new create edit update destroy ]
  resources :agreements, only: %i[ index new create edit update ]
  resources :monthly_customers, only: %i[ index new create edit update ] do
    resources :payments, controller: "monthly_payments", only: %i[ index create destroy ]
  end

  root "tickets#index"
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
