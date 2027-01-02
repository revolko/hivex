defmodule HivexWeb.Router do
  use HivexWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {HivexWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
    plug :fetch_session
  end

  pipeline :ensure_auth do
    plug Guardian.Plug.Pipeline,
      otp_app: :hivex,
      module: Hivex.Accounts.Guardian,
      error_handler: Hivex.Accounts.ErrorHandler

    plug Guardian.Plug.VerifySession
    plug Guardian.Plug.VerifyHeader
    plug Guardian.Plug.EnsureAuthenticated
    plug Guardian.Plug.LoadResource
    plug :assign_current_scope
  end

  pipeline :ensure_super do
    plug :ensure_super_user
  end

  pipeline :add_worker_scope do
    plug :assign_worker_scope
  end

  scope "/", HivexWeb do
    pipe_through :browser

    get "/", PageController, :home
  end

  scope "/api/v1", HivexWeb do
    pipe_through [:api, :ensure_auth, :ensure_super]

    post "/users/register", UserRegistrationController, :create
  end

  scope "/api/v1", HivexWeb do
    pipe_through [:api, :ensure_auth]

    # api auth
    put "/users/settings", UserSettingsController, :update
    get "/users/settings/confirm-email/:token", UserSettingsController, :confirm_email
    delete "/users/log-out", UserSessionController, :delete

    resources "/workers", WorkerController, except: [:new, :edit, :update] do
      pipe_through [:add_worker_scope]
      resources "/containers", ContainerController, only: [:index, :create]
      resources "/images", ImageController, only: [:index]
      post "/images/pull", ImageController, :pull
      post "/images/build", ImageController, :build
      post "/images/import", ImageController, :archived_import
      resources "/volumes", VolumeController, only: [:index, :create]
    end

    resources "/images", ImageController, only: [:show, :delete]
    patch "/images/:image_id", ImageController, :refresh
    resources "/containers", ContainerController, only: [:show, :delete]
    resources "/volumes", VolumeController, only: [:show, :delete]
  end

  scope "/api/v1", HivexWeb do
    pipe_through [:api]

    post "/users/log-in", UserSessionController, :create
    get "/users/log-in/:token", UserSessionController, :create
  end

  scope "/api/v1" do
    forward "/swagger", PhoenixSwagger.Plug.SwaggerUI,
      otp_app: :hivex,
      swagger_file: "swagger.json"
  end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:hivex, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: HivexWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end

  def swagger_info do
    %{
      info: %{
        version: "0.0.1",
        title: "Hivex",
        basePath: "/api/v1/"
      }
    }
  end

  # custom plugs
  defp assign_current_scope(conn, _opts) do
    scope = Guardian.Plug.current_resource(conn) |> Hivex.Accounts.Scope.for_user()
    assign(conn, :current_scope, scope)
  end

  defp assign_worker_scope(conn, _opts) do
    %{"worker_id" => worker_id} = conn.params

    assign(
      conn,
      :current_scope,
      Hivex.Workers.scope_worker!(conn.assigns.current_scope, worker_id)
    )
  end

  defp ensure_super_user(conn, _opts) do
    case conn.assigns.current_scope.user do
      %Hivex.Accounts.User{super: true} -> conn
      _ -> conn |> Plug.Conn.send_resp(:forbidden, "forbidden") |> Plug.Conn.halt()
    end
  end
end
