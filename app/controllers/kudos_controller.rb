class KudosController < ApplicationController
  before_action :load_parent, only: [:index]
  before_action :check_parent_visible, only: [:index]
  before_action :admin_logout_required, only: [:create, :destroy]
  before_action :users_only, only: [:destroy]
  before_action :reject_blocked_kudos, only: [:create]

  # can't interact w/ blocked users
  def reject_blocked_kudos
    commentable = Kudo.new(kudo_params).commentable
    return if commentable.nil?

    target = commentable.respond_to?(:work) ? commentable.work : commentable
    blocked_access_denied if target && blocked_relationship?(target)
  end

  def load_parent
    return @work = Work.find(params[:work_id]) if params[:work_id]

    @admin_post = AdminPost.find(params[:admin_post_id])
  end

  def check_parent_visible
    check_visibility_for(@work) if @work

    access_denied(redirect: root_path) if @admin_post&.draft?
  end

  def index
    kudos_target = @work || @admin_post
    @kudos = kudos_target.kudos.includes(:user).with_user
    @guest_kudos_count = kudos_target.kudos.by_guest.count

    respond_to do |format|
      format.html do
        @kudos = @kudos.order(id: :desc).paginate(
          page: params[:page],
          per_page: ArchiveConfig.MAX_KUDOS_TO_SHOW
        )
      end

      format.js do
        @kudos = @kudos.where("id < ?", params[:before].to_i) if params[:before]
      end
    end
  end

  def create
    @kudo = Kudo.new(kudo_params)
    if current_user.present?
      @kudo.user = current_user
    else
      @kudo.ip_address = request.remote_ip
    end

    if @kudo.save
      respond_to do |format|
        format.html do
          flash[:kudos_notice] = t(".success")
          redirect_to kudos_redirect_path(@kudo.commentable) and return
        end

        format.js do
          @commentable = @kudo.commentable
          @kudos = @commentable.kudos.with_user.includes(:user)
          render :create, status: :created
        end
      end
    else
      error_message = @kudo.errors.full_messages.first
      respond_to do |format|
        format.html do
          # If user is suspended or banned, JavaScript disabled, redirect user to dashboard with message instead.
          return if check_user_status

          flash[:kudos_error] = error_message
          redirect_to kudos_redirect_path(@kudo.commentable || root_path) and return
        end

        format.js do
          render json: { error_message: error_message }, status: :unprocessable_entity
        end
      end
    end
  rescue ActiveRecord::RecordNotUnique
    # Uniqueness checks at application level (Rails validations) are inherently
    # prone to race conditions. If we pass Rails validations but get rejected
    # by database unique indices, use the usual duplicate error message.
    #
    # https://api.rubyonrails.org/v5.1/classes/ActiveRecord/Validations/ClassMethods.html#method-i-validates_uniqueness_of-label-Concurrency+and+integrity
    error_message = t("activerecord.errors.models.kudo.taken")
    respond_to do |format|
      format.html do
        flash[:kudos_error] = error_message
        redirect_to kudos_redirect_path(@kudo&.commentable || root_path) and return
      end

      format.js do
        render json: { error_message: error_message }, status: :unprocessable_entity
      end
    end
  end

  def destroy
    kudo = current_user.kudos.find_by(id: params[:id])
    if kudo.nil?
      flash[:kudos_error] = t(".not_found")
      redirect_back_or_to(root_path) and return
    end

    commentable = kudo.commentable
    if kudo.retractable_by?(current_user)
      kudo.retract!
      flash[:kudos_notice] = t(".success")
    else
      flash[:kudos_error] = t(".not_allowed", hours: ArchiveConfig.KUDOS_RETRACT_WINDOW_HOURS)
    end
    redirect_to kudos_redirect_path(commentable)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    flash[:kudos_error] = t(".not_allowed", hours: ArchiveConfig.KUDOS_RETRACT_WINDOW_HOURS)
    redirect_to kudos_redirect_path(commentable || root_path)
  end

  private

  def kudos_redirect_path(commentable)
    redirect_path = url_from(request.referer.to_s.split("#", 2).first)
    redirect_path ? "#{redirect_path}#kudos_message" : polymorphic_path(commentable, anchor: "kudos_message")
  end

  def kudo_params
    params.require(:kudo).permit(:commentable_id, :commentable_type)
  end
end
