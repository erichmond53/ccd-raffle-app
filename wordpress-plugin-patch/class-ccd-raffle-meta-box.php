<?php
/**
 * Event meta box for The Events Calendar
 *
 * @package CCD_Raffle
 */

defined( 'ABSPATH' ) || exit;

class CCD_Raffle_Meta_Box {

    /**
     * Single instance
     */
    private static $instance = null;

    /**
     * Get instance
     */
    public static function instance() {
        if ( is_null( self::$instance ) ) {
            self::$instance = new self();
        }
        return self::$instance;
    }

    /**
     * Constructor
     */
    private function __construct() {
        add_action( 'add_meta_boxes', array( $this, 'add_meta_box' ) );
        add_action( 'save_post_tribe_events', array( $this, 'save_meta_box' ), 10, 2 );
    }

    /**
     * Add meta box to events
     */
    public function add_meta_box() {
        add_meta_box(
            'ccd_raffle_settings',
            __( '🎟️ 50/50 Raffle Settings', 'ccd-raffle' ),
            array( $this, 'render_meta_box' ),
            'tribe_events',
            'side',
            'high'
        );
    }

    /**
     * Render meta box
     */
    public function render_meta_box( $post ) {
        wp_nonce_field( 'ccd_raffle_meta_box', 'ccd_raffle_nonce' );

        $enabled = get_post_meta( $post->ID, '_ccd_raffle_enabled', true );
        $ticket_price = get_post_meta( $post->ID, '_ccd_raffle_ticket_price', true );
        $default_price = get_option( 'ccd_raffle_default_price', 5 );

        if ( empty( $ticket_price ) ) {
            $ticket_price = $default_price;
        }

        // Get stats if raffle is enabled
        $ticket_count = 0;
        $pot_value = 0;
        $winner = null;
        
        if ( $enabled ) {
            $ticket_count = CCD_Raffle_Tickets::get_event_ticket_count( $post->ID );
            $pot_value = CCD_Raffle_Tickets::get_pot_value( $post->ID );
            $winner = CCD_Raffle_Tickets::get_event_winner( $post->ID );
        }
        ?>
        <div class="ccd-raffle-meta-box">
            <p>
                <label>
                    <input type="checkbox" name="ccd_raffle_enabled" value="1" <?php checked( $enabled, '1' ); ?>>
                    <strong><?php _e( 'Enable 50/50 Raffle', 'ccd-raffle' ); ?></strong>
                </label>
            </p>

            <p>
                <label for="ccd_raffle_ticket_price">
                    <?php _e( 'Ticket Price ($):', 'ccd-raffle' ); ?>
                </label><br>
                <input type="number" id="ccd_raffle_ticket_price" name="ccd_raffle_ticket_price" 
                       value="<?php echo esc_attr( $ticket_price ); ?>" 
                       step="0.01" min="0" style="width: 80px;">
            </p>

            <?php if ( $enabled ) : ?>
                <hr>
                <div class="raffle-stats">
                    <p>
                        <strong><?php _e( 'Tickets Sold:', 'ccd-raffle' ); ?></strong> 
                        <?php echo number_format( $ticket_count ); ?>
                    </p>
                    <p>
                        <strong><?php _e( 'Total Pot:', 'ccd-raffle' ); ?></strong> 
                        $<?php echo number_format( $pot_value, 2 ); ?>
                    </p>
                    <p>
                        <strong><?php _e( 'Winner Prize:', 'ccd-raffle' ); ?></strong> 
                        $<?php echo number_format( $pot_value / 2, 2 ); ?>
                    </p>
                    
                    <?php if ( $winner ) : ?>
                        <div style="background: #d4edda; padding: 10px; border-radius: 4px; margin-top: 10px;">
                            <strong>🏆 <?php _e( 'Winner:', 'ccd-raffle' ); ?></strong><br>
                            #<?php echo str_pad( $winner->ticket_number, 4, '0', STR_PAD_LEFT ); ?><br>
                            <?php echo esc_html( $winner->customer_name ); ?>
                        </div>
                    <?php elseif ( $ticket_count > 0 ) : ?>
                        <p>
                            <a href="<?php echo admin_url( 'admin.php?page=ccd-raffle-draw&event=' . $post->ID ); ?>" 
                               class="button button-primary" style="width: 100%; text-align: center;">
                                <?php _e( 'Draw Winner', 'ccd-raffle' ); ?>
                            </a>
                        </p>
                    <?php endif; ?>
                </div>
            <?php endif; ?>

            <hr>
            <p class="description">
                <?php _e( 'Add the raffle purchase form to your event page with:', 'ccd-raffle' ); ?><br>
                <code>[raffle_tickets]</code>
            </p>

            <?php $this->render_dayof_parking_field( $post ); ?>
        </div>
        <?php
    }

    /**
     * Day-of parking pass product link -- lets the CCD Raffle App sell a
     * specific WooCommerce product as a day-of parking/admission pass for this
     * event. Opt-in: events with nothing selected here simply don't offer a
     * parking option in the app. Writes _ccd_dayof_parking_product_id, read by
     * CCD_Raffle_App_Api::get_dayof_product() in class-ccd-raffle-app-api.php.
     */
    private function render_dayof_parking_field( $post ) {
        $selected = (int) get_post_meta( $post->ID, '_ccd_dayof_parking_product_id', true );

        // Narrowed to products with "parking" or "day of" in the name so this
        // dropdown stays short on a shop with a large general catalog -- if a
        // product doesn't show up here, rename it to include one of those words.
        $candidates = array();
        if ( function_exists( 'wc_get_products' ) ) {
            $products = wc_get_products(
                array(
                    'status' => array( 'publish', 'private', 'draft' ),
                    'limit'  => -1,
                    'orderby' => 'title',
                    'order'   => 'ASC',
                )
            );
            foreach ( $products as $product ) {
                $name = $product->get_name();
                if ( false !== stripos( $name, 'parking' ) || false !== stripos( $name, 'day of' ) ) {
                    $candidates[] = $product;
                }
            }
        }
        ?>
        <hr>
        <p><strong>🅿️ <?php _e( 'Day-Of Parking Pass (App)', 'ccd-raffle' ); ?></strong></p>
        <p class="description">
            <?php _e( 'If set, staff can sell this as a walk-up parking/admission pass through the CCD Raffle App at this event.', 'ccd-raffle' ); ?>
        </p>
        <?php if ( empty( $candidates ) ) : ?>
            <p class="description" style="color:#b32d2e;">
                <?php _e( 'No matching WooCommerce products found. Create one with "Parking" or "Day Of" in its name (Private visibility recommended) to link it here.', 'ccd-raffle' ); ?>
            </p>
        <?php else : ?>
            <select name="ccd_dayof_parking_product_id" style="width:100%">
                <option value="0" <?php selected( $selected, 0 ); ?>><?php _e( '— None —', 'ccd-raffle' ); ?></option>
                <?php foreach ( $candidates as $product ) : ?>
                    <option value="<?php echo esc_attr( $product->get_id() ); ?>" <?php selected( $selected, $product->get_id() ); ?>>
                        <?php echo esc_html( $product->get_name() . ' — $' . $product->get_price() ); ?>
                    </option>
                <?php endforeach; ?>
            </select>
        <?php endif; ?>
        <?php
    }

    /**
     * Save meta box
     */
    public function save_meta_box( $post_id, $post ) {
        // Verify nonce
        if ( ! isset( $_POST['ccd_raffle_nonce'] ) || ! wp_verify_nonce( $_POST['ccd_raffle_nonce'], 'ccd_raffle_meta_box' ) ) {
            return;
        }

        // Check autosave
        if ( defined( 'DOING_AUTOSAVE' ) && DOING_AUTOSAVE ) {
            return;
        }

        // Check permissions
        if ( ! current_user_can( 'edit_post', $post_id ) ) {
            return;
        }

        // Save enabled status
        $enabled = isset( $_POST['ccd_raffle_enabled'] ) ? '1' : '0';
        update_post_meta( $post_id, '_ccd_raffle_enabled', $enabled );

        // Save ticket price
        if ( isset( $_POST['ccd_raffle_ticket_price'] ) ) {
            $price = floatval( $_POST['ccd_raffle_ticket_price'] );
            update_post_meta( $post_id, '_ccd_raffle_ticket_price', $price );
        }

        // Save (or clear) the day-of parking product link.
        if ( isset( $_POST['ccd_dayof_parking_product_id'] ) ) {
            $dayof_product_id = absint( $_POST['ccd_dayof_parking_product_id'] );
            if ( $dayof_product_id > 0 ) {
                update_post_meta( $post_id, '_ccd_dayof_parking_product_id', $dayof_product_id );
            } else {
                delete_post_meta( $post_id, '_ccd_dayof_parking_product_id' );
            }
        }

        // Initialize next ticket number if not set
        $next_number = get_post_meta( $post_id, '_ccd_raffle_next_number', true );
        if ( empty( $next_number ) ) {
            update_post_meta( $post_id, '_ccd_raffle_next_number', 1 );
        }
    }
}
