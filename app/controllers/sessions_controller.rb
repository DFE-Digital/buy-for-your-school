# frozen_string_literal: true

class SessionsController < ApplicationController
  skip_before_action :authenticate_user!
  protect_from_forgery except: :bypass_callback

  # @see CreateUser
  # @see UserSession
  def create
    user_session.persist_successful_dfe_sign_in_claim!(auth: auth_hash)
    user_session.invalidate_other_user_sessions(auth: auth_hash)
    user = CreateUser.new(auth: auth_hash).call

    case user
    when User
      redirect_to entry_path(user)
    when :invalid
      redirect_to root_path, notice: "Access Denied"
    when :no_organisation
      # TODO: record activity
      render "sessions/no_organisation_error"
    when :unsupported
      # TODO: record activity
      render "sessions/unsupported_organisation_error"
    end
  end
  alias_method :bypass_callback, :create

  def failure
    # DSI: report the DSI user uid in the session if it exists
    track_event("Sessions/Failure", dfe_sign_in_uid: session[:dfe_sign_in_uid])
    redirect_path = exit_path
    # DSI: users would need to signout manually to proceed otherwise
    if session.destroy
      redirect_to redirect_path, notice: I18n.t("banner.session.failure")
    end
  end

  # Redirect to root possibly via DFE_SIGN_IN_ISSUER
  #
  # @see UserSession
  def destroy
    issuer_url = user_session.sign_out_url.dup
    user_session.delete!

    if issuer_url
      redirect_to issuer_url, allow_other_host: true
    else
      redirect_to exit_path, notice: I18n.t("banner.session.destroy")
    end
  end

private

  # @return [UserSession]
  def user_session
    UserSession.new(session:, redirect_url: issuer_redirect_url)
  end

  # @return [OmniAuth::AuthHash]
  def auth_hash
    request.env["omniauth.auth"]
  end

  # @return [String, nil] "https://localhost:3000/procurement-support/new"
  # def origin
  #   request.env["omniauth.origin"]
  #   request.env["action_dispatch.request.unsigned_session_cookie"]["omniauth.origin"]
  #   request.env["rack.session"]["omniauth.origin"]
  #   request.env["omniauth.params"]
  # end

  # @return [Boolean]
  def find_framework_entrypoint?
    session[:faf_referrer].present?
  end

  def external_user_path
    session[:email_evaluator_link].presence || session[:email_school_buyer_link].presence || root_path
  end

  # Routing logic for users after authentication
  #
  # @return [String]
  def entry_path(user)
    if session[:mis_procurement] == true
      mis_before_you_start_path
    elsif session[:energy_onboarding] == true
      energy_case_tasks_path = session[:energy_case_tasks_path]
      energy_case_tasks_path.presence || energy_school_selection_path
    elsif user.internal?
      # proc ops / internal team members go to case management
      cms_entrypoint_path
    else
      # - default to the specify dashboard
      # - support request journeys start from the profile page
      find_framework_entrypoint? ? confirm_sign_in_framework_requests_path : external_user_path
    end
  end

  # @return [String]
  def exit_path
    if session[:mis_procurement]
      session.delete(:mis_procurement)
      return mis_start_path
    end

    if session[:energy_onboarding]
      session.delete(:energy_case_tasks_path)
      session.delete(:energy_onboarding)
      return energy_start_path
    end

    if session[:evaluator_signin_link]
      evaluator_signin_link = session[:evaluator_signin_link]
      session.delete(:email_evaluator_link)
      session.delete(:evaluator_signin_link)
      return evaluator_signin_link
    end

    if session[:school_buyer_signin_link]
      school_buyer_signin_link = session[:school_buyer_signin_link]
      session.delete(:email_school_buyer_link)
      session.delete(:school_buyer_signin_link)
      return school_buyer_signin_link
    end

    if find_framework_entrypoint?
      session.delete(:faf_referrer)
      return framework_requests_path
    end

    cms_signin_path
  end
end
