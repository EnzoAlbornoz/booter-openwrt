'use strict';
'require view';
'require form';
'require rpc';
'require poll';

const list = rpc.declare({
	object: 'service',
	method: 'list',
	params: ['name'],
	expect: { '': {} }
});

return view.extend({
	render: function() {
		const m = new form.Map('booter', _('Booter'), _('Serve Talos PXE clients on the local network.'));
		const s = m.section(form.NamedSection, 'main', 'booter');
		s.tab('network', _('Network'));
		s.tab('image', _('Talos image'));

		let o = s.taboption('network', form.Flag, 'enabled', _('Enable Booter'));
		o.rmempty = false;
		o = s.taboption('network', form.Value, 'api_advertise_address', _('Advertised IPv4 address'),
			_('Use the router address reachable by PXE clients. Required with multiple routable addresses.'));
		o.datatype = 'ip4addr("nomask")';
		o = s.taboption('network', form.Value, 'api_listen_address', _('API listen address'));
		o.datatype = 'ipaddr("nomask")';
		o.placeholder = _('All addresses');
		o = s.taboption('network', form.Value, 'api_port', _('API port'));
		o.datatype = 'port';
		o.placeholder = '50084';
		s.taboption('network', form.Flag, 'disable_dhcp_proxy', _('Disable DHCP proxy'));
		o = s.taboption('network', form.Value, 'dhcp_proxy_iface_or_ip', _('Proxy device or IP address'));
		o.placeholder = 'br-lan';
		o.depends('disable_dhcp_proxy', '0');
		o.retain = true;
		o = s.taboption('network', form.Flag, 'disable_dhcp_proxy_broadcast', _('Disable DHCP broadcasts'),
			_('Keep checked when dnsmasq serves DHCP here. Configure DHCP to direct PXE clients to Booter on UDP 4011.'));
		o.depends('disable_dhcp_proxy', '0');
		o.retain = true;
		o.rmempty = false;
		s.taboption('network', form.Flag, 'debug', _('Debug logging'));

		o = s.taboption('image', form.Value, 'talos_version', _('Talos version'));
		o.placeholder = _('Latest stable');
		s.taboption('image', form.Flag, 'secure_boot_enabled', _('Serve Secure Boot UKI'));
		o = s.taboption('image', form.Value, 'schematic_id', _('Schematic ID'));
		const extensions = s.taboption('image', form.DynamicList, 'extensions', _('System extensions'));
		extensions.placeholder = 'siderolabs/qemu-guest-agent';
		const args = s.taboption('image', form.Value, 'extra_kernel_args', _('Extra kernel arguments'),
			_('Booter logs these arguments. Avoid including secrets.'));
		o.validate = function(section, value) {
			if (value && (extensions.formvalue(section)?.length || args.formvalue(section)))
				return _('Clear extensions and extra kernel arguments before using a schematic ID.');
			return true;
		};
		o = s.taboption('image', form.Value, 'image_factory_base_url', _('Image Factory URL'));
		o.placeholder = 'https://factory.talos.dev';
		o = s.taboption('image', form.Value, 'image_factory_pxe_base_url', _('PXE base URL'));
		o.placeholder = 'https://pxe.factory.talos.dev';

		const status = E('p', {}, _('Checking Booter status…'));
		poll.add(async function() {
			try {
				const services = await list('booter');
				const running = Object.values(services.booter?.instances || {}).some(i => i.running);
				status.textContent = running ? _('Booter is running') : _('Booter is stopped');
			} catch (e) {
				status.textContent = _('Booter status unavailable');
			}
		}, 5);
		return m.render().then(node => E('div', {}, [status, node]));
	}
});
